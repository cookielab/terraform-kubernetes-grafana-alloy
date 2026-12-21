# Grafana Alloy Terraform Module

This module deploys Grafana Alloy to collect metrics/traces/logs from various sources in a Kubernetes cluster.

## Overview

The module is designed for flexible deployment of Grafana Alloy with different configurations:

- **Cluster Module** - Collects metrics from Kubernetes cluster (pods, services, kubelet, cAdvisor)
- **Node Module** - Collects node-level metrics using node_exporter
- **Kafka Module** - Collects JMX metrics from Kafka brokers
- **AWS Module** - Collects metrics from AWS services via CloudWatch
- **Single Module** - Collects traces and metrics using OpenTelemetry protocol, Prometheus Alert rules which needs to be single point of processing
- **OpenTelemetry Collector Module** - Collects telemetry data (traces and metrics) using the OpenTelemetry protocol and forwards them to Grafana Tempo and Mimir backends
- **Loki Logs Module** - Collects logs from Kubernetes pods and forwards them to Loki with support for annotation-based filtering and multi-tenancy


## Architecture

The module supports:

- Scaling to multiple replicas for high availability 
- Clustering for load distribution
- Flexible configuration using River format
- Collection of metrics to Prometheus-compatible endpoints
- Collection of logs to Loki
- Collection of traces and metrics via OpenTelemetry protocol
- Support for OpenTelemetry Collector deployment and configuration
- Configurable resource limits for agents

## Modules

The module contains the following submodules:

- `cluster` - For collecting Kubernetes metrics
- `node` - For collecting system metrics from nodes
- `kafka` - For collecting Kafka JMX metrics
- `aws` - For collecting AWS CloudWatch metrics
- `single` - For collecting OpenTelemetry traces and metrics, Prometheus Alert rules which needs to be single point of processing
- `otel-collector` - For collecting OpenTelemetry traces and metrics using the OpenTelemetry Collector protocol
- `loki-logs` - For collecting and forwarding Kubernetes pod logs to Loki

Each module can be used independently or in combination based on requirements.


# Grafana Alloy Terraform module

## Usage
### Cluster Module for k8s metrics

```
module "grafana_alloy_k8s" {
  source  = "./modules/cluster"

  kubernetes_cluster_name = "somecluster"
  kubernetes_namespace    = "cluster-apps"

  agent_name         = "clustered"
  clustering_enabled = true
  replicas           = 3

  config = [<<-EOF
    k8s_pods "my" {
      metrics_output = prometheus.remote_write.default.receiver
    }

    k8s_services "my" {
      metrics_output = prometheus.remote_write.default.receiver
    }

    k8s_cadvisor "my" {
      metrics_output = prometheus.remote_write.default.receiver
    }

    k8s_kubelet "my" {
      metrics_output = prometheus.remote_write.default.receiver
    }
    EOF
  ]

  metrics = {
    endpoint = "https://mimir.example.com:443/api/v1/push"
  }
}
```

### OTel Collector Module

```hcl
module "grafana_alloy_otel_collector_prod" {
  providers = {
    kubernetes = kubernetes.prod
    helm       = helm.prod
  }
  source  = "cookielab/grafana-alloy/kubernetes//modules/otel-collector"
  version = "1.0.6"

  kubernetes_cluster_name = "my-cluster"
  kubernetes_namespace    = "cluster-apps"
  kubernetes_kind         = "daemonset"

  metrics = {
    endpoint = "https://mimir.example.com/api/v1/push"
    tenant   = "my-tenant"
  }

  otel = {
    endpoint                 = "https://tempo.example.com"
    tenant_id                = "my-tenant"
    datadog_receiver_enabled = true
    datadog_port             = 8126
    statsd_receiver_enabled  = true # DogStatsD over UDP, forwarded to metrics endpoint
    statsd_port              = 8125
    # Optional statsd_exporter mapping, e.g. store a timer as a histogram
    statsd_mapping_config = yamlencode({
      mappings = [{
        match             = "my.app.request_duration"
        name              = "my_app_request_duration"
        observer_type     = "histogram"
        histogram_options = { buckets = [10, 50, 100, 500, 1000] }
      }]
    })
  }

  agent_resources = {
    requests = {
      cpu    = "50m"
      memory = "128Mi"
    }
    limits = {
      cpu    = "100m"
      memory = "128Mi"
    }
  }

  pod_disruption_budget = {
    enabled = false
  }

  stability_level = "experimental"
}
```
NOTE: OTel components are not cluster-capable and some require single point of processing (ie. traces)

### OTel Collector — single instance with ingress and Bearer Token auth

```hcl
variable "otlp_bearer_token" {
  type      = string
  sensitive = true
}

module "grafana_alloy_otel_collector" {
  source  = "cookielab/grafana-alloy/kubernetes//modules/otel-collector"
  version = "1.0.6"

  kubernetes_cluster_name = "my-cluster"
  kubernetes_namespace    = "monitoring"

  # Custom Helm release name — results in "grafana-alloy-otel-anthropic"
  agent_name = "otel-anthropic"

  replicas           = 1
  clustering_enabled = false

  otel = {
    endpoint     = "https://tempo.example.com:443"
    bearer_token = var.otlp_bearer_token
  }

  metrics = {
    endpoint = "https://mimir.example.com/api/v1/push"
    tenant   = "my-tenant"
  }

  ingress = {
    enabled            = true
    ingress_class_name = "traefik-prod"
    hosts              = ["otel.example.com"]
    port               = 4318
    tls = [
      {
        secret_name = "otel-tls"
        hosts       = ["otel.example.com"]
      }
    ]
  }
}
```

### Loki Logs Module for k8s pod logs

```hcl
module "grafana_alloy_loki_logs" {
  source = "./modules/loki-logs"
  loki = {
    url = "http://loki-gateway.monitoring.svc.cluster.local:80/loki/api/v1/push"
    tenant_id = "default"
  }
  kubernetes_namespace = "monitoring"
  kubernetes_cluster_name = "utils"
}
```

For working examples, look into the submodules

### Kubernetes usage resources

```
  agent_resources = {
    requests = {
      cpu    = "100m"
      memory = "100Mi"
    }
    limits = {
      cpu    = "1"
      memory = "1Gi"
    }
  }
```

Please note, when limits are undefined, requests values are used for limits too.

### Ingress

```hcl
ingress = {
  enabled            = true
  ingress_class_name = "nginx"
  hosts              = ["alloy.example.com"]
  annotations = {
    "cert-manager.io/cluster-issuer" = "letsencrypt"
  }
}
```

Ingress routes to the Alloy UI on port `12345` by default. To expose another HTTP-capable listener, set `ingress.port`, for example `4318` for the OTLP HTTP receiver.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.3.0, < 2.0.0 |
| <a name="requirement_helm"></a> [helm](#requirement\_helm) | >= 3.0.0 |
| <a name="requirement_kubernetes"></a> [kubernetes](#requirement\_kubernetes) | >= 2.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_helm"></a> [helm](#provider\_helm) | >= 3.0.0 |
| <a name="provider_kubernetes"></a> [kubernetes](#provider\_kubernetes) | >= 2.0.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [helm_release.grafana_alloy](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [kubernetes_config_map_v1.grafana_alloy](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/config_map_v1) | resource |
| [kubernetes_secret_v1.grafana_alloy](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/secret_v1) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_agent_name"></a> [agent\_name](#input\_agent\_name) | Name of the Grafana Alloy. | `string` | n/a | yes |
| <a name="input_agent_resources"></a> [agent\_resources](#input\_agent\_resources) | Resources for the Grafana Alloy | <pre>object({<br/>    requests = optional(object({<br/>      cpu    = optional(string, "100m")<br/>      memory = optional(string, "256Mi")<br/>    }), {})<br/>    limits = optional(object({<br/>      cpu    = optional(string, null)<br/>      memory = optional(string, null)<br/>    }), {})<br/>  })</pre> | `{}` | no |
| <a name="input_autoscaling"></a> [autoscaling](#input\_autoscaling) | Autoscaling (HPA) configuration for Grafana Alloy. Automatically enabled when clustering\_enabled = true. | <pre>object({<br/>    min_replicas                      = optional(number, 2)<br/>    max_replicas                      = optional(number, 5)<br/>    target_cpu_utilization_percentage = optional(number, 80)<br/>  })</pre> | `{}` | no |
| <a name="input_aws"></a> [aws](#input\_aws) | Grafana Alloy AWS configuration | <pre>object({<br/>    account = optional(string, "")<br/>    region  = optional(string, "")<br/>  })</pre> | `{}` | no |
| <a name="input_chart_version"></a> [chart\_version](#input\_chart\_version) | Helm chart version of Grafana Alloy | `string` | `"1.14.3"` | no |
| <a name="input_clustering_enabled"></a> [clustering\_enabled](#input\_clustering\_enabled) | Enable Grafana Alloy clustering. The k8s\_cadvisor, k8s\_kubelet, k8s\_pods and k8s\_services scrapes and the Loki pod logs (api method) then split their targets across the replicas. Other integrations do not use clustering. | `bool` | `false` | no |
| <a name="input_config"></a> [config](#input\_config) | Grafana Alloy River configuration. Some configuration should be provided. You're encouraged to use the provided templates. You can also provide your completely own config with `default_config_enabled = false`. | `list(string)` | `[]` | no |
| <a name="input_controller_resources"></a> [controller\_resources](#input\_controller\_resources) | Resources for the Grafana Alloy controller | <pre>object({<br/>    requests = optional(object({<br/>      cpu    = optional(string, "1m")<br/>      memory = optional(string, "5Mi")<br/>    }), {})<br/>    limits = optional(object({<br/>      cpu    = optional(string, "100m")<br/>      memory = optional(string, "50Mi")<br/>    }), {})<br/>  })</pre> | `{}` | no |
| <a name="input_default_config_enabled"></a> [default\_config\_enabled](#input\_default\_config\_enabled) | Enable default Grafana Alloy config templates. NOTE: Set this to `false` only if you want to use your own config without the enclosed templates. | `bool` | `true` | no |
| <a name="input_envs"></a> [envs](#input\_envs) | Additional environment variables for the Grafana Alloy. You can use this attribute to provide additional secrets without exposing them in the config map output. | `map(string)` | `{}` | no |
| <a name="input_global_tolerations"></a> [global\_tolerations](#input\_global\_tolerations) | Global tolerations for the Grafana Alloy | <pre>list(object({<br/>    key               = string<br/>    operator          = string<br/>    value             = optional(string)<br/>    effect            = string<br/>    tolerationSeconds = optional(number)<br/>  }))</pre> | `[]` | no |
| <a name="input_host_network"></a> [host\_network](#input\_host\_network) | Enable hostNetwork for the Grafana Alloy controller. When null, defaults to true for daemonset and false for deployment. | `bool` | `null` | no |
| <a name="input_host_volumes"></a> [host\_volumes](#input\_host\_volumes) | Extra volumes to mount to the Grafana Alloy. This is needed for some integrations like node\_exporter. | <pre>list(object({<br/>    name       = string<br/>    host_path  = string<br/>    mount_path = string<br/>  }))</pre> | `[]` | no |
| <a name="input_iam_role_arn"></a> [iam\_role\_arn](#input\_iam\_role\_arn) | This role is for assuming by cloudwatch exporter | `string` | `""` | no |
| <a name="input_image"></a> [image](#input\_image) | Image registry for Grafana Alloy. This is meant to be used with custom pull-through proxies/registries. | <pre>object({<br/>    registry   = optional(string, "docker.io")<br/>    repository = optional(string, "grafana/alloy")<br/>  })</pre> | `{}` | no |
| <a name="input_ingress"></a> [ingress](#input\_ingress) | Ingress configuration for Grafana Alloy. The selected ingress port defaults to the Alloy UI port and is also exposed through the Service when needed. | <pre>object({<br/>    enabled            = optional(bool, false)<br/>    ingress_class_name = optional(string, null)<br/>    annotations        = optional(map(string), {})<br/>    labels             = optional(map(string), {})<br/>    path               = optional(string, "/")<br/>    path_type          = optional(string, "Prefix")<br/>    hosts              = optional(list(string), [])<br/>    extra_paths        = optional(list(any), [])<br/>    tls = optional(list(object({<br/>      secret_name = optional(string)<br/>      hosts       = optional(list(string), [])<br/>    })), [])<br/>    port = optional(number, 12345)<br/>  })</pre> | `{}` | no |
| <a name="input_integrations"></a> [integrations](#input\_integrations) | Grafana Alloy integrations configuration | <pre>object({<br/>    otel_collector       = optional(bool, false)<br/>    loki_logs            = optional(bool, false)<br/>    k8s_cadvisor         = optional(bool, false)<br/>    k8s_kubelet          = optional(bool, false)<br/>    k8s_mimir_rules      = optional(bool, false)<br/>    k8s_pods             = optional(bool, false)<br/>    k8s_services         = optional(bool, false)<br/>    node_exporter        = optional(bool, false)<br/>    aws_alb              = optional(bool, false)<br/>    aws_rds              = optional(bool, false)<br/>    aws_sqs              = optional(bool, false)<br/>    aws_mq               = optional(bool, false)<br/>    aws_opensearch       = optional(bool, false)<br/>    remote_write_metrics = optional(bool, true)<br/>    kafka_jmx_metrics    = optional(bool, false)<br/>  })</pre> | `{}` | no |
| <a name="input_k8s_node_label_selector"></a> [k8s\_node\_label\_selector](#input\_k8s\_node\_label\_selector) | Kubernetes label selector of the nodes that the k8s\_cadvisor and k8s\_kubelet scrapes read, for example "purpose!=ci". Empty: all nodes. | `string` | `""` | no |
| <a name="input_k8s_pods"></a> [k8s\_pods](#input\_k8s\_pods) | Grafana Alloy scrape settings for K8S pods | <pre>object({<br/>    scrape_pods_global     = optional(bool, false)<br/>    scrape_pods_annotation = optional(string, "prometheus_io_scrape")<br/>    label_drop_regex       = optional(string, "")<br/>    label_keep_regex       = optional(string, "")<br/>  })</pre> | `{}` | no |
| <a name="input_kafka_jmx_metrics"></a> [kafka\_jmx\_metrics](#input\_kafka\_jmx\_metrics) | Grafana Alloy scrape JMX kafka metrics | <pre>object({<br/>    scrape_interval       = optional(string, "1m")<br/>    scrape_timeout        = optional(string, "30s")<br/>    scrape_period         = optional(string, "1m")<br/>    kafka_broker_list     = optional(list(string), [])<br/>    distinguisher         = optional(string, "default")<br/>    metrics_endpoint_path = optional(string, "/metrics")<br/>  })</pre> | `{}` | no |
| <a name="input_kubernetes_cluster_name"></a> [kubernetes\_cluster\_name](#input\_kubernetes\_cluster\_name) | Kubernetes cluster name. NOTE: This gets injected into labels/attributes of all collected data. | `string` | n/a | yes |
| <a name="input_kubernetes_kind"></a> [kubernetes\_kind](#input\_kubernetes\_kind) | Grafana Alloy Kubernetes resource kind. Valid values are "deployment" or "daemonset". If you want to use clustering, you should use "deployment" with multiple replicas. | `string` | `"deployment"` | no |
| <a name="input_kubernetes_namespace"></a> [kubernetes\_namespace](#input\_kubernetes\_namespace) | Kubernetes namespace to deploy the Grafana Alloy into. NOTE: The namespace must exist and be available for deployment! | `string` | n/a | yes |
| <a name="input_kubernetes_security_context"></a> [kubernetes\_security\_context](#input\_kubernetes\_security\_context) | Kubernetes security context configuration for the Grafana Alloy. This is needed with node\_exporter to run privileged and as root (UID 0). | <pre>object({<br/>    runAsUser  = optional(number)<br/>    privileged = optional(bool)<br/>  })</pre> | `{}` | no |
| <a name="input_live_debug"></a> [live\_debug](#input\_live\_debug) | Enable live debug for the Grafana Alloy | `bool` | `false` | no |
| <a name="input_loki"></a> [loki](#input\_loki) | Grafana Alloy scrape settings for Loki logs. process\_stages is a snippet of loki.process stages (stage.json, stage.labels, ...) that runs on each pod log line before the write to Loki. | <pre>object({<br/>    url                    = optional(string, "http://loki:3100")<br/>    tenant_id              = optional(string, "default")<br/>    username               = optional(string, "admin")<br/>    password               = optional(string, "admin")<br/>    auth_enabled           = optional(bool, false)<br/>    remote_timeout         = optional(string, "30s")<br/>    scrape_pods_global     = optional(bool, true)<br/>    scrape_pods_annotation = optional(string, "loki.logs.enabled")<br/>    scrape_logs_method     = optional(string, "api")<br/>    process_stages         = optional(string, "")<br/>  })</pre> | `{}` | no |
| <a name="input_metrics"></a> [metrics](#input\_metrics) | Grafana Alloy metrics endpoint of Prometheus-compatible receiver. NOTE: You must provide the base URL of the API. Use bearer\_token for Bearer auth or username+password for Basic auth. | <pre>object({<br/>    endpoint     = optional(string, "http://mimir:9090")<br/>    tenant       = optional(string, null)<br/>    backend_type = optional(string, "mimir")<br/>    ssl_enabled  = optional(bool, true)<br/>    bearer_token = optional(string, null)<br/>    username     = optional(string, null)<br/>    password     = optional(string, null)<br/>  })</pre> | `{}` | no |
| <a name="input_otel"></a> [otel](#input\_otel) | Grafana Alloy OTel configuration. Set service\_graphs\_enabled = false or span\_metrics\_enabled = false to drop the servicegraph or spanmetrics connector, for example when Tempo's metrics-generator computes those metrics instead. Set datadog\_receiver\_enabled = true to additionally receive Datadog-format traces and metrics on datadog\_port. Set statsd\_receiver\_enabled = true to receive StatsD/DogStatsD metrics over UDP on statsd\_port and forward them as Prometheus metrics; statsd\_mapping\_config optionally takes a statsd\_exporter mapping config (YAML), e.g. to store timers/distributions as histograms. Set bearer\_token to require Bearer Token authentication on the OTLP receiver. | <pre>object({<br/>    http_port                 = optional(number, 4318)<br/>    grpc_port                 = optional(number, 4317)<br/>    endpoint                  = optional(string, "http://tempo:4318")<br/>    tenant_id                 = optional(string, null)<br/>    service_graphs_enabled    = optional(bool, true)<br/>    service_graphs_dimensions = optional(list(string), [])<br/>    span_metrics_enabled      = optional(bool, true)<br/>    span_metrics_dimensions   = optional(list(string), [])<br/>    datadog_receiver_enabled  = optional(bool, false)<br/>    datadog_port              = optional(number, 8126)<br/>    statsd_receiver_enabled   = optional(bool, false)<br/>    statsd_port               = optional(number, 8125)<br/>    statsd_mapping_config     = optional(string, null)<br/>    bearer_token              = optional(string, null)<br/>    logs_enabled              = optional(bool, false)<br/>  })</pre> | `{}` | no |
| <a name="input_pod_disruption_budget"></a> [pod\_disruption\_budget](#input\_pod\_disruption\_budget) | Grafana Alloy pod disruption budget configuration | <pre>object({<br/>    enabled         = optional(bool)<br/>    min_available   = optional(number)<br/>    max_unavailable = optional(number)<br/>  })</pre> | <pre>{<br/>  "enabled": true,<br/>  "max_unavailable": null,<br/>  "min_available": 1<br/>}</pre> | no |
| <a name="input_priority_class_name"></a> [priority\_class\_name](#input\_priority\_class\_name) | PriorityClass for the Grafana Alloy pods. Use e.g. "system-node-critical" for a daemonset so its pods can preempt workloads on full nodes. | `string` | `""` | no |
| <a name="input_replicas"></a> [replicas](#input\_replicas) | Number of Grafana Alloy replicas. NOTE: Only valid for `kubernetes_kind = "deployment"`. | `number` | `1` | no |
| <a name="input_stability_level"></a> [stability\_level](#input\_stability\_level) | n/a | `string` | `"generally-available"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_otel_endpoints"></a> [otel\_endpoints](#output\_otel\_endpoints) | Exposed OTel endpoints |
<!-- END_TF_DOCS -->
