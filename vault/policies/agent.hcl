# What the agent may do: read its own secrets, and copy the vault for the backup (the copy is
# encrypted; it opens only with your keys). It can't read secret/person, nor write anything.
path "secret/data/agent/*" {
  capabilities = ["read"]
}
path "secret/metadata/agent/*" {
  capabilities = ["list"]
}
path "secret/metadata/agent" {
  capabilities = ["list"]
}
# to end its own token (secret lock)
path "auth/token/revoke-self" {
  capabilities = ["update"]
}
path "sys/storage/raft/snapshot" {
  capabilities = ["read"]
}
