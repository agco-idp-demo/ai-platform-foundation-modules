# GCP Cloud Run Load Balancer

Creates a global external Application Load Balancer (`EXTERNAL_MANAGED`) in front of one
or more Cloud Run services, using serverless NEGs. TLS with a custom certificate is
**opt-in** through `enable_ssl`: the load balancer can go live on plain HTTP first and
move to HTTPS later without changing its IP address or rebuilding the backends.

## What it creates

| Resource | When | Notes |
|---|---|---|
| `google_compute_region_network_endpoint_group.serverless` | always, one per backend | `SERVERLESS` NEG pointing at the Cloud Run service. |
| `google_compute_backend_service.this` | always, one per backend | `EXTERNAL_MANAGED`, request logging on. Optional CDN, Cloud Armor and IAP. |
| `google_compute_url_map.this` | always | Default backend plus optional host and path rules. |
| `google_compute_global_address.this` | `create_address = true` and no `address_name` | Static IPv4 shared by the HTTP and HTTPS rules. |
| `google_compute_target_http_proxy.this` + `google_compute_global_forwarding_rule.http` | SSL off, or SSL on with `http_redirect` | Port 80. Serves the backends when SSL is off; redirects to HTTPS when it is on. |
| `google_compute_url_map.http_redirect` | SSL on and `http_redirect` | 301 to HTTPS, query string kept. |
| `google_compute_target_https_proxy.this` + `google_compute_global_forwarding_rule.https` | `enable_ssl = true` | Port 443. |
| `google_compute_ssl_certificate.custom` | `enable_ssl = true` and `ssl_certificate_pem` set | Created from the PEM inputs. |
| `google_compute_ssl_policy.this` | `enable_ssl = true` and no `ssl_policy` given | `TLS_1_2` / `MODERN` by default. |

## Usage

### HTTP only (no certificate yet)

```hcl
module "cloud_run_lb" {
  source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/cloud/gcp/cloud-run-lb?ref=<tag>"

  project_id = var.project_id
  name       = "vizion"
  region     = var.location

  backends = {
    app = { service_name = module.cloud_run_service.service_name }
  }
}
```

### HTTPS with a custom certificate

Reference a certificate that already exists in the project, by name (the module looks
up its self link):

```hcl
  enable_ssl            = true
  ssl_certificate_names = ["vizion-cert"]
```

or by self link:

```hcl
  enable_ssl       = true
  ssl_certificates = ["projects/my-project/global/sslCertificates/vizion-cert"]
```

or let the module create it from PEM content, for example read from Secret Manager:

```hcl
data "google_secret_manager_secret_version" "tls_cert" {
  secret = "vizion-tls-cert"
}

data "google_secret_manager_secret_version" "tls_key" {
  secret = "vizion-tls-key"
}

module "cloud_run_lb" {
  # ...
  enable_ssl = true
  ssl_certificate_pem = {
    certificate = data.google_secret_manager_secret_version.tls_cert.secret_data
    private_key = data.google_secret_manager_secret_version.tls_key.secret_data
  }
}
```

Turning `enable_ssl` from `false` to `true` adds the HTTPS proxy and the 443 rule and
switches the port-80 proxy from serving traffic to redirecting it. The NEGs, backends,
URL map and IP address are not touched, so DNS does not change.

## Inputs

### Required

| Variable | Type | Impact |
|---|---|---|
| `project_id` | string | Project for every resource. |
| `name` | string | Prefix for every resource name. 1-30 characters, lowercase, digits and hyphens. Force-new on everything. |
| `region` | string | Default region of the Cloud Run services, used by the NEGs. |
| `backends` | map(object) | Cloud Run services keyed by a short name (1-20 characters). Fields below. |

`backends` fields:

| Field | Default | Impact |
|---|---|---|
| `service_name` | — | Cloud Run service name, not its URL. |
| `region` | `var.region` | Override for a service in another region. |
| `enable_cdn` | `false` | Cloud CDN on the backend. |
| `security_policy` | `null` | Cloud Armor policy self link. |
| `log_sample_rate` | `1.0` | Share of requests logged, 0 to 1. |
| `enable_iap` | `false` | IAP with the Google-managed OAuth client. See the IAP note below. |

### Optional

| Variable | Type | Default | Values and impact |
|---|---|---|---|
| `default_backend` | string | first key in sorted order | Backend for requests no host rule matches. Must be a key of `backends`. |
| `host_rules` | list(object) | `[]` | `{ hosts, backend, path_rules = [{ paths, backend }] }`. Routes hostnames and paths to specific backends. |
| `enable_ssl` | bool | `false` | `false`: HTTP on port 80 only, and every input below except `create_address`, `address`, `address_name` and `labels` is ignored. `true`: HTTPS on 443; a certificate is required. |
| `ssl_certificates` | list(string) | `[]` | Self links of existing certificates. |
| `ssl_certificate_names` | list(string) | `[]` | Names of existing global certificates in `project_id`. Looked up only when `enable_ssl` is true, so they can be set before the certificate exists. |
| `ssl_certificate_pem` | object, sensitive | `null` | `{ certificate, private_key }` in PEM. See the warning below. |
| `ssl_policy` | string | `null` | Existing SSL policy self link. When null the module creates one. |
| `min_tls_version` | string | `"TLS_1_2"` | For the module-created policy. |
| `ssl_profile` | string | `"MODERN"` | `COMPATIBLE`, `MODERN` or `RESTRICTED`, for the module-created policy. |
| `http_redirect` | bool | `true` | With SSL on, redirect port 80 to HTTPS. `false` closes port 80. |
| `create_address` | bool | `false` | Reserve a static IP. Ignored when `address_name` is set. |
| `address` | string | `null` | Existing global IPv4 address, as an IP literal. Use with `create_address = false`. |
| `address_name` | string | `null` | Name of an existing global address in `project_id`, e.g. `cadifai-test-static-ip-lb`. The module reads its IP and creates none. Mutually exclusive with `address`. |
| `labels` | map(string) | `{}` | Applied to the address and forwarding rules. |

## Outputs

| Output | Description |
|---|---|
| `ip_address` | Public IPv4 of the load balancer. Point the DNS A record here. |
| `ssl_enabled` | Value of `enable_ssl`. |
| `url` | `http://<ip>` or `https://<ip>` depending on `enable_ssl`. |
| `url_map_id` | URL map ID. |
| `http_proxy_id` | Port-80 proxy ID, or null when port 80 is closed. |
| `https_proxy_id` | HTTPS proxy ID, or null when SSL is off. |
| `backend_service_ids` | Map of backend service IDs keyed like `backends`. |
| `neg_ids` | Map of NEG IDs keyed like `backends`. |
| `ssl_certificate_self_links` | Certificates on the HTTPS proxy. Empty when SSL is off. |
| `ssl_policy_self_link` | SSL policy on the HTTPS proxy, or null when SSL is off. |

## Notes

> ⚠️ **The private key is stored in Terraform state** when `ssl_certificate_pem` is used.
> The state bucket must be restricted accordingly. To keep the key out of state, create
> the certificate outside Terraform and pass its name in `ssl_certificate_names` or its
> self link in `ssl_certificates`.

- **Lock down Cloud Run ingress.** Once traffic goes through the load balancer, set the
  Cloud Run service's `ingress` to `INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER`. Otherwise the
  `run.app` URL stays public and bypasses Cloud Armor and IAP.
- **Plain HTTP is unencrypted.** `enable_ssl = false` is meant as a temporary state until
  the certificate is available.
- **DNS** is not managed here. Create an A record for the certificate's hostname pointing
  at `ip_address`.
- **Certificate rotation**: changing the PEM inputs creates a new certificate before the
  old one is deleted, so the proxy is never left without one.
- **IAP** needs the IAP service agent
  (`service-<project-number>@gcp-sa-iap.iam.gserviceaccount.com`) to have
  `roles/run.invoker` on the Cloud Run service, and IAP is only useful with SSL on.
- Serverless NEGs do not support health checks or backend timeouts. The request timeout
  is the Cloud Run service's `timeout`.
