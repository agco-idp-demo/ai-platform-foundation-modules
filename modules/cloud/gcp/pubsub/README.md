Copyright 2026 AGCO

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

     http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.

# pubsub

Creates one Pub/Sub topic and the subscriptions on it, with optional schema, dead-letter topic and
publisher access. A subscription with `push_endpoint` pushes each message to that URL with an OIDC
token; one without is a pull subscription.

## Usage

```hcl
module "data_events" {
  source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/cloud/gcp/pubsub?ref=<tag>"

  project_id              = "prj-t-mfg-engg-ai-lys0"
  topic_name              = "agentic-rft-nps-data-events"
  message_storage_regions = ["europe-west3"]
  labels                  = { application = "agentic-quality-mesh", environment = "tst" }

  publishers = ["serviceAccount:databricks-publisher@other-project.iam.gserviceaccount.com"]

  subscriptions = {
    "agentic-rft-nps-data-events-to-trigger" = {
      push_endpoint              = "https://agentic-rft-nps-cloud-run-trigger-service-531944108385.europe-west3.run.app/events"
      oidc_service_account_email = "project-service-account@prj-t-mfg-engg-ai-lys0.iam.gserviceaccount.com"
    }
  }

  dead_letter_max_delivery_attempts = 10
}
```

## What the module decides for you

- Subscriptions never expire. Pub/Sub's default deletes a subscription after 31 days without
  activity, which would silently stop a quiet event path.
- A push subscription always sends an OIDC token. The token's `audience` defaults to
  `push_endpoint` without its path or query, e.g. `https://my-service-123456789.europe-west3.run.app`
  for `https://my-service-123456789.europe-west3.run.app/events`. Cloud Run checks the audience
  against the service URL, so a path in the audience would get every push rejected. Set `audience`
  only when the receiver expects something else.
- Only `https://` push endpoints are accepted.
- With `dead_letter_max_delivery_attempts` set, every subscription in the module dead-letters to
  `<topic_name>-dead-letter`, and a pull subscription of the same name keeps those messages for
  7 days so they can be inspected or replayed. That name is reserved while dead-lettering is on: a
  subscription in `subscriptions` with the same name stops the plan with an error.
- Access is additive (`_iam_member`). Bindings made outside the module are left alone.

## Prerequisites

- The identity running the apply needs `roles/pubsub.admin` in the project.
- A push subscription with an OIDC token needs `iam.serviceAccounts.actAs` on
  `oidc_service_account_email` for the identity running the apply (`roles/iam.serviceAccountUser`).
- `oidc_service_account_email` needs `roles/run.invoker` on the target Cloud Run service. This
  module does not grant it.
- The Pub/Sub service agent `service-<PROJECT_NUMBER>@gcp-sa-pubsub.iam.gserviceaccount.com` signs
  the OIDC token, so it needs `iam.serviceAccounts.getOpenIdToken` on `oidc_service_account_email`.
  Google grants it in projects created after 8 April 2021; older projects need
  `roles/iam.serviceAccountTokenCreator` granted by hand.
- Dead-lettering creates the Pub/Sub service agent identity (`google_project_service_identity`),
  which needs `serviceusage.services.generateServiceIdentity`.
- With `kms_key_name`, the Pub/Sub service agent needs `roles/cloudkms.cryptoKeyEncrypterDecrypter`
  on the key.

## Pushing to Cloud Run

- A Cloud Run service with internal-only ingress accepts pushes from a subscription in the same
  project (or the same VPC Service Controls perimeter).
- Pub/Sub delivers at least once, so the same message can arrive twice. The receiver must ignore
  a message it has already handled.
- The receiver must answer within `ack_deadline_seconds` (default 60). A slower answer counts as a
  failure and the message is sent again. Start long work in the background and answer at once.
- Any non-2xx answer is retried with backoff between `minimum_backoff` and `maximum_backoff`.

## Policy checks

Checkov and trivy report no findings for this module. Topics use Google-managed encryption unless
`kms_key_name` is set.

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.3 |
| <a name="requirement_google"></a> [google](#requirement\_google) | >= 6, < 8 |
| <a name="requirement_google-beta"></a> [google-beta](#requirement\_google-beta) | >= 6, < 8 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_google"></a> [google](#provider\_google) | 7.46.1 |
| <a name="provider_google-beta"></a> [google-beta](#provider\_google-beta) | 7.46.1 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [google-beta_google_project_service_identity.pubsub](https://registry.terraform.io/providers/hashicorp/google-beta/latest/docs/resources/google_project_service_identity) | resource |
| [google_pubsub_schema.schema](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/pubsub_schema) | resource |
| [google_pubsub_subscription.dead_letter](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/pubsub_subscription) | resource |
| [google_pubsub_subscription.subscriptions](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/pubsub_subscription) | resource |
| [google_pubsub_subscription_iam_member.dead_letter_subscriber](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/pubsub_subscription_iam_member) | resource |
| [google_pubsub_topic.dead_letter](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/pubsub_topic) | resource |
| [google_pubsub_topic.topic](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/pubsub_topic) | resource |
| [google_pubsub_topic_iam_member.dead_letter_publisher](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/pubsub_topic_iam_member) | resource |
| [google_pubsub_topic_iam_member.publishers](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/pubsub_topic_iam_member) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_dead_letter_max_delivery_attempts"></a> [dead\_letter\_max\_delivery\_attempts](#input\_dead\_letter\_max\_delivery\_attempts) | When set, creates the dead-letter topic and a pull subscription on it, and moves a message there from any subscription after this many failed deliveries. 5 to 100. Null creates no dead-letter topic. While set, no entry in `subscriptions` may be named `<topic_name>-dead-letter`. | `number` | `null` | no |
| <a name="input_kms_key_name"></a> [kms\_key\_name](#input\_kms\_key\_name) | The KMS key used for CMEK encryption of the topics. Leave empty to use Google-managed encryption. The Pub/Sub service agent needs `roles/cloudkms.cryptoKeyEncrypterDecrypter` on the key. | `string` | `""` | no |
| <a name="input_labels"></a> [labels](#input\_labels) | Labels applied to every topic and subscription the module creates. | `map(string)` | `{}` | no |
| <a name="input_message_retention_duration"></a> [message\_retention\_duration](#input\_message\_retention\_duration) | How long the topics keep messages after publishing, so a subscription can replay them, e.g. `86400s`. Null keeps no messages on the topic. | `string` | `null` | no |
| <a name="input_message_storage_regions"></a> [message\_storage\_regions](#input\_message\_storage\_regions) | Regions where Pub/Sub may store messages, e.g. ["europe-west3"]. Empty applies no restriction beyond the organization policy. | `list(string)` | `[]` | no |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | The project in which to create the topic and its subscriptions. | `string` | n/a | yes |
| <a name="input_publishers"></a> [publishers](#input\_publishers) | Members granted `roles/pubsub.publisher` on the topic, with their principal type, e.g. `serviceAccount:publisher@my-project.iam.gserviceaccount.com`. | `list(string)` | `[]` | no |
| <a name="input_schema"></a> [schema](#input\_schema) | Optional message schema. Messages that do not match are refused at publish time.<br/><br/>  schema = {<br/>    type       = "AVRO"<br/>    definition = file("event.avsc")<br/>    encoding   = "JSON"<br/>  } | <pre>object({<br/>    type       = string<br/>    definition = string<br/>    encoding   = optional(string, "JSON")<br/>  })</pre> | `null` | no |
| <a name="input_subscriptions"></a> [subscriptions](#input\_subscriptions) | Subscriptions on the topic, keyed by subscription name. A subscription with `push_endpoint`<br/>is a push subscription and must set `oidc_service_account_email`; one without is a pull<br/>subscription.<br/><br/>  subscriptions = {<br/>    "my-topic-to-trigger" = {<br/>      push\_endpoint              = "https://my-service-123456789.europe-west3.run.app/events"<br/>      oidc\_service\_account\_email = "invoker@my-project.iam.gserviceaccount.com"<br/>    }<br/>  }<br/><br/>- `audience`: the OIDC token audience. Defaults to `push_endpoint` without its path, e.g.<br/>  `https://my-service-123456789.europe-west3.run.app`, which is what Cloud Run checks.<br/>- `filter`: a Pub/Sub filter on message attributes, e.g. `attributes.data_product = "rework-history"`.<br/>- `ack_deadline_seconds`: 10 to 600, default 60.<br/>- `message_retention_duration`: how long unacknowledged messages are kept, default `604800s` (7 days).<br/>- `minimum_backoff` and `maximum_backoff`: wait between retries, default `10s` and `600s`. | <pre>map(object({<br/>    push_endpoint              = optional(string)<br/>    oidc_service_account_email = optional(string)<br/>    audience                   = optional(string)<br/>    filter                     = optional(string)<br/>    ack_deadline_seconds       = optional(number, 60)<br/>    message_retention_duration = optional(string, "604800s")<br/>    minimum_backoff            = optional(string, "10s")<br/>    maximum_backoff            = optional(string, "600s")<br/>  }))</pre> | `{}` | no |
| <a name="input_topic_name"></a> [topic\_name](#input\_topic\_name) | The topic name. The dead-letter topic and subscription, when enabled, are named `<topic_name>-dead-letter`, and the schema `<topic_name>-schema`. | `string` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_dead_letter_subscription_id"></a> [dead\_letter\_subscription\_id](#output\_dead\_letter\_subscription\_id) | The pull subscription on the dead-letter topic, or null when dead-lettering is off. |
| <a name="output_dead_letter_topic_id"></a> [dead\_letter\_topic\_id](#output\_dead\_letter\_topic\_id) | The dead-letter topic ID, or null when dead-lettering is off. |
| <a name="output_schema_id"></a> [schema\_id](#output\_schema\_id) | The schema ID, or null when no schema is set. |
| <a name="output_subscription_ids"></a> [subscription\_ids](#output\_subscription\_ids) | The subscription IDs, keyed by subscription name. |
| <a name="output_topic_id"></a> [topic\_id](#output\_topic\_id) | The topic ID, `projects/<project>/topics/<name>`. |
| <a name="output_topic_name"></a> [topic\_name](#output\_topic\_name) | The topic name. |
