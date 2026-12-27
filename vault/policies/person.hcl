# You. It replaces the root token, which configure.sh throws away.
path "*" {
  capabilities = ["create", "read", "update", "patch", "delete", "list", "sudo"]
}
