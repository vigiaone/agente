# OpenBao for one work machine: one node, on disk, TLS, audited.
# Reached only from this machine (docker-compose.yml publishes it on 127.0.0.1).
ui           = false
api_addr     = "https://127.0.0.1:8200"
cluster_addr = "https://127.0.0.1:8201"
log_level    = "info"

listener "tcp" {
  address         = "0.0.0.0:8200" # inside the container
  tls_cert_file   = "/openbao/tls/cert.pem"
  tls_key_file    = "/openbao/tls/key.pem"
  tls_min_version = "tls13"
}

# raft, even with one node, so the vault can be backed up while it runs (backup.sh)
storage "raft" {
  path    = "/openbao/file"
  node_id = "work-machine"
}

# every request, with the values hashed: who read which secret, and when
audit "file" "log" {
  options {
    file_path = "/openbao/logs/audit.log"
    mode      = "0600"
  }
}
