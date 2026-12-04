# Changelog

## [0.3.1](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/compare/v0.3.0...v0.3.1) (2026-12-04)


### Code Refactoring

* **gcp:** move agco modules under modules/cloud/gcp ([#66](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/66)) ([1ac18e0](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/1ac18e00646a66cff8336135685716525dfeb7c9))

## [0.3.0](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/compare/v0.2.0...v0.3.0) (2026-12-03)


### Features

* **ml-modeling-gp:** add Path 2b WIF, self actAs, impersonators, and FiftyOne secret ([#59](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/59)) ([55346b0](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/55346b04f64ce4002a29178d81b8a6c1d7da8362))


### Bug Fixes

* **ml-modeling-gp:** avoid Terraform 1.9-1.11 validation crash in var.service_accounts github_wif_repositories ([#64](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/64)) ([e50e9ef](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/e50e9efe61641a093e538a1ac2243f4784175927))


### Documentation

* **ml-modeling-gp:** update examples/basic/README.md for PR [#59](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/59) inputs and outputs ([#65](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/65)) ([60a4ffe](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/60a4ffe35af3a7ff14467c7a5e10673e10d9d6d8))

## [0.2.0](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/compare/v0.1.0...v0.2.0) (2026-12-02)


### Features

* **ml-modeling-gp:** add optional Voxel 51 raw-images bucket IAM bridge ([#57](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/57)) ([46e85af](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/46e85af540f82c89148daa9284de8bdbd3e7370b))

## [0.1.0](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/compare/v0.0.1...v0.1.0) (2026-11-17)


### Features

* **agco:** add cloud_armor_policy module [624] ([#47](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/47)) ([5300415](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/53004153afbdc1a0fdad30a65fb4e0a8bffdd19a))
* **agco:** add compute_address module wrapping Google's address module [834] ([#34](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/34)) ([c7c7b68](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/c7c7b686a287d565dc87777bb052ccde1a24d9b9))
* **agco:** add gateway_api_channel to gke_cluster [624] ([#46](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/46)) ([eb6f26f](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/eb6f26fc3f9f8a7e36c5de0af75468344192b7eb))
* **agco:** add gcs_bucket module wrapping Google's simple_bucket [843] ([#32](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/32)) ([b2e0354](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/b2e0354f66c505ced1d73b680afc20f613e8cee6))
* **agco:** add GPU node pool support to management_cluster [841] ([#30](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/30)) ([6c28439](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/6c28439cc23dd53548173134c77983cd2d93a276))
* **agco:** GCS FUSE add-on and starting node count for management_cluster [849] ([#20](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/20)) ([487c12f](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/487c12f4561481fc2fc7ceb0ba6a351957e32c8d))
* **gcp-gke, gcp-filestore:** add GKE and Filestore modules with caller-defined node pools ([5645364](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/56453644a1d45ac0a5a5136ac3a80bc6a84b03a5))
* **gcp:** add ml-modelling-gp terraform module ([#21](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/21)) ([8f47125](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/8f47125900f427f57e7bcab1062b6095e4339d7b))
* **gcp:** add model-armor template module ([#44](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/44)) ([fd238ad](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/fd238ad2b8359e8d2d066e521ae38704c6c7c943))
* **gcp:** add vertex-ai module to manage the GenAI cache config ([#26](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/26)) ([453330c](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/453330c6dffc82001f5898a6b66b01ddeafaf5a2))
* **gcp:** adding cloud run required modules ([#16](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/16)) ([49b8ac1](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/49b8ac1631713bb27c2d024ebc72f76311724de4))
* **k8s-argocd:** add Argo CD module with production defaults [423] ([#4](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/4)) ([2406eaf](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/2406eaf8db4e6dae775f042817ff1e0b5d337ae6))
* **k8s-argocd:** materialise the ingress TLS certificate into extra namespaces [482] ([#9](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/9)) ([40050f3](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/40050f3c7982f3cfe08874c12722433c9e040052))
* **k8s-argocd:** read the github app private key from secret manager… ([#7](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/7)) ([e47f0dd](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/e47f0dd6391e776d11789fcd7fad361bcddecc5b))
* **kubernetes:** add internal-load-balancer and external-service modules [835] ([#35](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/35)) ([30ca67b](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/30ca67bdab090f0c5f3543c3efdd2a0003883764))
* **modules:** add gcp pubsub module ([#17](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/17)) ([ab3264f](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/ab3264f947247fb6eb63f0b26d1b40ddbcfab17f))
* **modules:** adding gcp document-ai module ([#14](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/14)) ([7efab4a](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/7efab4a782bf1441234fb93749860dda4e98af61))
* **terraform-modules:** scaffold foundation repo with multicloud modules, docs/examples, tests, and CI filters ([8d5be5a](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/8d5be5a78325331c701ca343e874d92c72df1b70))


### Bug Fixes

* **agco:** put on-demand non-GPU pools first so the default pool avoids spot and GPU types [841] ([#31](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/31)) ([a000d7f](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/a000d7f666271680925c848e757f32ba3a96dda3))
* **gcp:** manage the Document AI processor directly to support google provider 7 ([#27](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/issues/27)) ([31efdea](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/31efdeadd0a16fd2c5f2fd0e5132df4cd0d35bcb))
* replace deprecated 'module' with 'call_module_type' in .tflint.hcl ([43f9072](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/43f90729e0c5abae11e6841097cf6e1b2581fa56))
* use plan command in helm-release tftest (validate is not a valid command) ([dc924a7](https://github.com/AGCO-AI-Platform-Engineering/ai-platform-foundation-modules/commit/dc924a7065a271849d8f9208b9ced14a404607b9))
