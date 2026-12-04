output "addresses" {
  description = "Reserved IP of each address, keyed by name."
  value       = { for name, address in module.address : name => address.addresses[0] }
}

output "self_links" {
  description = "Self link of each address, keyed by name."
  value       = { for name, address in module.address : name => address.self_links[0] }
}
