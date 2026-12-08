# AGCO Vertex AI Memory Bank

Creates a Vertex AI Agent Engine that only hosts a
[Memory Bank](https://docs.cloud.google.com/agent-builder/agent-engine/memory-bank/overview):
long-term memory for agents. No agent code is deployed to it. Applications use the engine's
resource name (output `id`).

Built from the plain `google_vertex_ai_reasoning_engine` resource: Google's vertex-ai Agent
Engine module has no Memory Bank settings. `context_spec` needs `hashicorp/google >= 8.2`.
A runnable example is in
[`docs/examples/cloud/gcp/vertex-ai-memory-bank`](../../../../docs/examples/cloud/gcp/vertex-ai-memory-bank).

## What it sets

| Area | Setting |
|---|---|
| Deletion | `deletion_policy = "PREVENT"` by default: Terraform refuses to destroy the engine |
| Labels | Required |
| Models | Service defaults unless `generation_model` / `embedding_model` are set; a bare model ID becomes the full publisher path in the engine's project and region |
| Lifetimes | Memories do not expire unless `ttl` is set |
| Encryption | Google-managed by default; a Cloud KMS key through `kms_key_name` |

## Usage

```hcl
module "memory_bank" {
  source = "git::https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules.git//modules/cloud/gcp/vertex-ai-memory-bank?ref=<tag>"

  project_id   = "prj-t-example"
  region       = "europe-west4"
  display_name = "my-agent-memory"
  labels       = { managed-by = "terraform", environment = "tst", owner = "ai-platform" }
}
```

The application reads the engine with the `id` output
(`projects/<project>/locations/<region>/reasoningEngines/<id>`).

## Deletion

`deletion_policy` is a Terraform-side setting:

- `PREVENT` (default): destroy fails. Set another value and apply first.
- `DELETE`: delete the engine; the API refuses while memories exist.
- `FORCE`: delete the engine together with its memories.
- `ABANDON`: only remove it from state; the engine and memories stay.

## Inputs

| Name | Description | Default |
|---|---|---|
| `project_id` | Project of the engine | required |
| `region` | Vertex AI region; ForceNew | required |
| `display_name` | Display name | required |
| `labels` | Engine labels | required |
| `description` | Engine description | `null` |
| `deletion_policy` | `PREVENT`, `DELETE`, `FORCE` or `ABANDON` | `PREVENT` |
| `kms_key_name` | Cloud KMS key; ForceNew | `null` |
| `generation_model` | Model that extracts memories (ID or full path) | `null` (service default) |
| `embedding_model` | Embedding model for similarity search (ID or full path) | `null` (service default) |
| `disable_memory_revisions` | Do not keep memory revisions | `null` |
| `ttl` | `default_ttl`, `memory_revision_default_ttl`, `granular` (`create_ttl`, `generate_created_ttl`, `generate_updated_ttl`), in seconds (`"86400s"`) | `null` |
| `customization_configs` | Per scope keys: `managed_topics`, `custom_topics`, `enable_third_person_memories`, `disable_natural_language_memories` | `[]` |

Not exposed: generation triggers, consolidation, few-shot generation examples and structured
memory schemas. Add them when a consumer needs them.

## Outputs

| Name | Description |
|---|---|
| `id` | `projects/<project>/locations/<region>/reasoningEngines/<id>` |
| `name` | Server-generated engine ID |
| `region` | Region of the engine |
| `memory_bank` | The engine resource |

## Permissions

- Applying identity: `aiplatform.reasoningEngines.create`, `update`, `delete` and `get`, for
  example through `roles/aiplatform.admin` or `roles/aiplatform.user`.
- Application identity: `roles/aiplatform.memoryUser` (create, generate, retrieve, update and
  delete memories). Read-only callers: `roles/aiplatform.memoryViewer`.

## Provider

`hashicorp/google >= 8.2, < 9`.
