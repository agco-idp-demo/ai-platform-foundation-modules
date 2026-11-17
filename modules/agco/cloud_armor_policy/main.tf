###############################################
#  AGCO Cloud Armor policy
#
#  A thin wrapper around Google's cloud-armor module for a global backend security policy, the kind
#  attached to an external Application Load Balancer (for example a GKE Gateway through a
#  GCPBackendPolicy). The interface is this module's own: WAF rule sets and IP rules only.
###############################################

module "policy" {
  source  = "GoogleCloudPlatform/cloud-armor/google"
  version = "9.0.0"

  project_id          = var.project_id
  name                = var.name
  description         = var.description
  type                = "CLOUD_ARMOR"
  default_rule_action = var.default_rule_action
  log_level           = var.log_level
  labels              = var.labels

  layer_7_ddos_defense_enable = var.adaptive_protection

  pre_configured_rules = {
    for name, rule in var.waf_rules : name => {
      action            = rule.action
      priority          = rule.priority
      description       = rule.description
      preview           = rule.preview
      target_rule_set   = rule.target_rule_set
      sensitivity_level = rule.sensitivity_level
    }
  }

  security_rules = {
    for name, rule in var.ip_rules : name => {
      action        = rule.action
      priority      = rule.priority
      description   = rule.description
      preview       = rule.preview
      src_ip_ranges = rule.src_ip_ranges
    }
  }
}
