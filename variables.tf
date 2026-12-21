variable "kubernetes_namespace" {
  type        = string
  description = "Kubernetes namespace to deploy the Grafana Alloy into. NOTE: The namespace must exist and be available for deployment!"
}

variable "kubernetes_cluster_name" {
  type        = string
  description = "Kubernetes cluster name. NOTE: This gets injected into labels/attributes of all collected data."
}

variable "agent_name" {
  type        = string
  description = "Name of the Grafana Alloy."
}

variable "kubernetes_kind" {
  type        = string
  default     = "deployment"
  description = "Grafana Alloy Kubernetes resource kind. Valid values are \"deployment\" or \"daemonset\". If you want to use clustering, you should use \"deployment\" with multiple replicas."

  validation {
    condition     = contains(["deployment", "daemonset"], var.kubernetes_kind)
    error_message = "Valid values for kubernetes_kind are \"deployment\" or \"daemonset\"."
  }
}

variable "replicas" {
  type        = number
  default     = 1
  description = "Number of Grafana Alloy replicas. NOTE: Only valid for `kubernetes_kind = \"deployment\"`."
}

variable "clustering_enabled" {
  type        = bool
  default     = false
  description = "Enable Grafana Alloy clustering. The k8s_cadvisor, k8s_kubelet, k8s_pods and k8s_services scrapes and the Loki pod logs (api method) then split their targets across the replicas. Other integrations do not use clustering."
}

variable "k8s_node_label_selector" {
  type        = string
  default     = ""
  description = "Kubernetes label selector of the nodes that the k8s_cadvisor and k8s_kubelet scrapes read, for example \"purpose!=ci\". Empty: all nodes."

  validation {
    condition     = !can(regex("[\"\\\\]", var.k8s_node_label_selector))
    error_message = "k8s_node_label_selector must not contain a double quote or a backslash."
  }
}

variable "default_config_enabled" {
  type        = bool
  default     = true
  description = "Enable default Grafana Alloy config templates. NOTE: Set this to `false` only if you want to use your own config without the enclosed templates."
}

variable "config" {
  type        = list(string)
  default     = []
  description = "Grafana Alloy River configuration. Some configuration should be provided. You're encouraged to use the provided templates. You can also provide your completely own config with `default_config_enabled = false`."
}

variable "agent_resources" {
  type = object({
    requests = optional(object({
      cpu    = optional(string, "100m")
      memory = optional(string, "256Mi")
    }), {})
    limits = optional(object({
      cpu    = optional(string, null)
      memory = optional(string, null)
    }), {})
  })
  default     = {}
  description = "Resources for the Grafana Alloy"
}

variable "kubernetes_security_context" {
  type = object({
    runAsUser  = optional(number)
    privileged = optional(bool)
  })
  default     = {}
  description = "Kubernetes security context configuration for the Grafana Alloy. This is needed with node_exporter to run privileged and as root (UID 0)."
}

variable "controller_resources" {
  type = object({
    requests = optional(object({
      cpu    = optional(string, "1m")
      memory = optional(string, "5Mi")
    }), {})
    limits = optional(object({
      cpu    = optional(string, "100m")
      memory = optional(string, "50Mi")
    }), {})
  })
  default     = {}
  description = "Resources for the Grafana Alloy controller"
}

variable "chart_version" {
  type        = string
  description = "Helm chart version of Grafana Alloy"
  default     = "1.14.3"
}

variable "image" {
  type = object({
    registry   = optional(string, "docker.io")
    repository = optional(string, "grafana/alloy")
  })
  default     = {}
  description = "Image registry for Grafana Alloy. This is meant to be used with custom pull-through proxies/registries."
}

variable "metrics" {
  type = object({
    endpoint     = optional(string, "http://mimir:9090")
    tenant       = optional(string, null)
    backend_type = optional(string, "mimir")
    ssl_enabled  = optional(bool, true)
    bearer_token = optional(string, null)
    username     = optional(string, null)
    password     = optional(string, null)
  })
  default     = {}
  description = "Grafana Alloy metrics endpoint of Prometheus-compatible receiver. NOTE: You must provide the base URL of the API. Use bearer_token for Bearer auth or username+password for Basic auth."

  validation {
    condition     = contains(["mimir", "prometheus"], var.metrics.backend_type)
    error_message = "Valid values for metrics.backend_type are \"mimir\" or \"prometheus\"."
  }
}

variable "otel" {
  type = object({
    http_port                 = optional(number, 4318)
    grpc_port                 = optional(number, 4317)
    endpoint                  = optional(string, "http://tempo:4318")
    tenant_id                 = optional(string, null)
    service_graphs_enabled    = optional(bool, true)
    service_graphs_dimensions = optional(list(string), [])
    span_metrics_enabled      = optional(bool, true)
    span_metrics_dimensions   = optional(list(string), [])
    datadog_receiver_enabled  = optional(bool, false)
    datadog_port              = optional(number, 8126)
    statsd_receiver_enabled   = optional(bool, false)
    statsd_port               = optional(number, 8125)
    statsd_mapping_config     = optional(string, null)
    bearer_token              = optional(string, null)
    logs_enabled              = optional(bool, false)
  })
  default     = {}
  description = "Grafana Alloy OTel configuration. Set service_graphs_enabled = false or span_metrics_enabled = false to drop the servicegraph or spanmetrics connector, for example when Tempo's metrics-generator computes those metrics instead. Set datadog_receiver_enabled = true to additionally receive Datadog-format traces and metrics on datadog_port. Set statsd_receiver_enabled = true to receive StatsD/DogStatsD metrics over UDP on statsd_port and forward them as Prometheus metrics; statsd_mapping_config optionally takes a statsd_exporter mapping config (YAML), e.g. to store timers/distributions as histograms. Set bearer_token to require Bearer Token authentication on the OTLP receiver."

  validation {
    condition     = var.otel.statsd_mapping_config == null || can(yamldecode(var.otel.statsd_mapping_config).mappings)
    error_message = "otel.statsd_mapping_config must be a statsd_exporter mapping config in YAML with a top-level \"mappings\" key."
  }
}

variable "host_volumes" {
  type = list(object({
    name       = string
    host_path  = string
    mount_path = string
  }))
  default     = []
  description = "Extra volumes to mount to the Grafana Alloy. This is needed for some integrations like node_exporter."
}

variable "envs" {
  type        = map(string)
  default     = {}
  sensitive   = true
  description = "Additional environment variables for the Grafana Alloy. You can use this attribute to provide additional secrets without exposing them in the config map output."
}

variable "iam_role_arn" {
  type        = string
  default     = ""
  description = "This role is for assuming by cloudwatch exporter"
}

variable "kafka_jmx_metrics" {
  type = object({
    scrape_interval       = optional(string, "1m")
    scrape_timeout        = optional(string, "30s")
    scrape_period         = optional(string, "1m")
    kafka_broker_list     = optional(list(string), [])
    distinguisher         = optional(string, "default")
    metrics_endpoint_path = optional(string, "/metrics")
  })
  default     = {}
  description = "Grafana Alloy scrape JMX kafka metrics"
}

variable "global_tolerations" {
  type = list(object({
    key               = string
    operator          = string
    value             = optional(string)
    effect            = string
    tolerationSeconds = optional(number)
  }))
  default     = []
  description = "Global tolerations for the Grafana Alloy"
}

variable "k8s_pods" {
  type = object({
    scrape_pods_global     = optional(bool, false)
    scrape_pods_annotation = optional(string, "prometheus_io_scrape")
    label_drop_regex       = optional(string, "")
    label_keep_regex       = optional(string, "")
  })
  default     = {}
  description = "Grafana Alloy scrape settings for K8S pods"
}

variable "aws" {
  type = object({
    account = optional(string, "")
    region  = optional(string, "")
  })
  default     = {}
  description = "Grafana Alloy AWS configuration"
}

variable "loki" {
  type = object({
    url                    = optional(string, "http://loki:3100")
    tenant_id              = optional(string, "default")
    username               = optional(string, "admin")
    password               = optional(string, "admin")
    auth_enabled           = optional(bool, false)
    remote_timeout         = optional(string, "30s")
    scrape_pods_global     = optional(bool, true)
    scrape_pods_annotation = optional(string, "loki.logs.enabled")
    scrape_logs_method     = optional(string, "api")
    process_stages         = optional(string, "")
  })
  default     = {}
  description = "Grafana Alloy scrape settings for Loki logs. process_stages is a snippet of loki.process stages (stage.json, stage.labels, ...) that runs on each pod log line before the write to Loki."

  validation {
    condition     = contains(["file", "api"], var.loki.scrape_logs_method)
    error_message = "Valid values for loki.scrape_logs_method are \"file\" or \"api\"."
  }
}

variable "integrations" {
  type = object({
    otel_collector       = optional(bool, false)
    loki_logs            = optional(bool, false)
    k8s_cadvisor         = optional(bool, false)
    k8s_kubelet          = optional(bool, false)
    k8s_mimir_rules      = optional(bool, false)
    k8s_pods             = optional(bool, false)
    k8s_services         = optional(bool, false)
    node_exporter        = optional(bool, false)
    aws_alb              = optional(bool, false)
    aws_rds              = optional(bool, false)
    aws_sqs              = optional(bool, false)
    aws_mq               = optional(bool, false)
    aws_opensearch       = optional(bool, false)
    remote_write_metrics = optional(bool, true)
    kafka_jmx_metrics    = optional(bool, false)
  })
  default     = {}
  description = "Grafana Alloy integrations configuration"
}

variable "stability_level" {
  type    = string
  default = "generally-available"
}

variable "live_debug" {
  type        = bool
  default     = false
  description = "Enable live debug for the Grafana Alloy"
}

variable "autoscaling" {
  type = object({
    min_replicas                      = optional(number, 2)
    max_replicas                      = optional(number, 5)
    target_cpu_utilization_percentage = optional(number, 80)
  })
  default     = {}
  description = "Autoscaling (HPA) configuration for Grafana Alloy. Automatically enabled when clustering_enabled = true."
}

variable "host_network" {
  type        = bool
  default     = null
  description = "Enable hostNetwork for the Grafana Alloy controller. When null, defaults to true for daemonset and false for deployment."
}

variable "priority_class_name" {
  type        = string
  default     = ""
  description = "PriorityClass for the Grafana Alloy pods. Use e.g. \"system-node-critical\" for a daemonset so its pods can preempt workloads on full nodes."
}

variable "ingress" {
  type = object({
    enabled            = optional(bool, false)
    ingress_class_name = optional(string, null)
    annotations        = optional(map(string), {})
    labels             = optional(map(string), {})
    path               = optional(string, "/")
    path_type          = optional(string, "Prefix")
    hosts              = optional(list(string), [])
    extra_paths        = optional(list(any), [])
    tls = optional(list(object({
      secret_name = optional(string)
      hosts       = optional(list(string), [])
    })), [])
    port = optional(number, 12345)
  })
  default     = {}
  description = "Ingress configuration for Grafana Alloy. The selected ingress port defaults to the Alloy UI port and is also exposed through the Service when needed."

  validation {
    condition     = contains(["Prefix", "Exact", "ImplementationSpecific"], var.ingress.path_type)
    error_message = "Valid values for ingress.path_type are \"Prefix\", \"Exact\", or \"ImplementationSpecific\"."
  }

  validation {
    condition     = var.ingress.port > 0 && var.ingress.port < 65536
    error_message = "ingress.port must be a valid TCP port between 1 and 65535."
  }
}

variable "pod_disruption_budget" {
  type = object({
    enabled         = optional(bool)
    min_available   = optional(number)
    max_unavailable = optional(number)
  })
  default = {
    enabled         = true
    min_available   = 1
    max_unavailable = null
  }
  description = "Grafana Alloy pod disruption budget configuration"
}
