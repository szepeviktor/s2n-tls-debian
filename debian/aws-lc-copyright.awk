# Debian copyright files reference the common Apache license instead of
# repeating its full text. Preserve every upstream attribution and other license.
/^Apache License 2.0$/ {
    print "Apache License 2.0"
    print "See /usr/share/common-licenses/Apache-2.0 for the complete license text."
    skipping_apache = 1
    next
}
skipping_apache && /^ISC License$/ { skipping_apache = 0 }
!skipping_apache { print }
