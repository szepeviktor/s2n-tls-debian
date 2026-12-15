#!/usr/bin/env bash
set -euo pipefail

# Verify the installed files, not the separate upstream test build.
multiarch=$(dpkg-architecture -qDEB_HOST_MULTIARCH)
library="/usr/lib/$multiarch/libs2n.so.1"
for binary in /usr/bin/s2nc /usr/bin/s2nd "$library"; do
    readelf -d "$binary" >> build/linkage.log
    if readelf -d "$binary" | grep -Eq 'NEEDED.*lib(crypto|ssl)'; then
        echo "Unexpected external crypto dependency: $binary" >&2
        exit 1
    fi
done
# Public AWS-LC/OpenSSL entry points must not leak from the runtime library.
nm -D --defined-only "$library" > build/exported-symbols.log
if grep -Eq ' (EVP_|OPENSSL_|RSA_|EC_KEY_|s2n\$)' build/exported-symbols.log; then
    echo 'Unexpected public libcrypto symbols in libs2n' >&2
    exit 1
fi

# Exercise libs2n-dev's CMake export without an external crypto dependency.
mkdir -p build/consumer
cat > build/consumer/CMakeLists.txt <<'EOF'
cmake_minimum_required(VERSION 3.16)
project(s2n_consumer C)
find_package(s2n CONFIG REQUIRED)
add_executable(consumer main.c)
target_link_libraries(consumer PRIVATE AWS::s2n)
EOF
cat > build/consumer/main.c <<'EOF'
#include <s2n.h>
int main(void) {
    if (s2n_init() != 0) return 1;
    struct s2n_config *config = s2n_config_new();
    if (config == NULL) return 2;
    if (s2n_config_set_cipher_preferences(config, "cnsa_2") != 0) return 3;
    if (s2n_config_free(config) != 0) return 4;
    return s2n_cleanup() != 0;
}
EOF
cmake -S build/consumer -B build/consumer-build -DCMAKE_DISABLE_FIND_PACKAGE_crypto=TRUE
cmake --build build/consumer-build --parallel 2
build/consumer-build/consumer

# Generate a current ML-DSA-87 identity using system OpenSSL, then use it
# with AWS-LC. The client verifies both trust and hostname; no --insecure.
openssl genpkey -algorithm ML-DSA-87 -out build/pq.key
openssl req -new -x509 -key build/pq.key -out build/pq.crt -days 1 \
    -subj /CN=localhost -addext subjectAltName=DNS:localhost
stdbuf -oL s2nd --ciphers cnsa_2 --cert build/pq.crt --key build/pq.key \
    --negotiate 127.0.0.1 18443 > build/pq-server.log 2>&1 &
server_pid=$!
trap 'kill "$server_pid" 2>/dev/null || true' EXIT
# Wait for the listener, without opening a connection that would consume it.
for _attempt in {1..100}; do
    if grep -q 'Listening on' build/pq-server.log; then
        break
    fi
    kill -0 "$server_pid"
    sleep 0.1
done
timeout 20 s2nc --ciphers cnsa_2 --ca-file build/pq.crt localhost 18443 \
    < /dev/null > build/pq-client.log 2>&1 || {
        cat build/pq-server.log build/pq-client.log
        exit 1
    }
cat build/pq-client.log
grep -q 'libcrypto: AWS-LC' build/pq-client.log
grep -q 'Actual protocol version: 34' build/pq-client.log
grep -q 'Cipher negotiated: TLS_AES_256_GCM_SHA384' build/pq-client.log
grep -q 'KEM Group: MLKEM1024' build/pq-client.log
grep -q 'Server signature negotiated: MLDSA' build/pq-client.log
