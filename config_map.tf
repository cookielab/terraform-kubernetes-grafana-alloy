resource "kubernetes_config_map_v1" "grafana_alloy" {
  metadata {
    name      = format("%s-config", local.agent_name)
    namespace = var.kubernetes_namespace
  }

  data = merge({
    (local.agent_config_key) = join("\n", concat(
      flatten(var.default_config_enabled ? [
        [
          var.integrations.k8s_cadvisor ? templatefile("${path.module}/templates/k8s_cadvisor.river.tmpl", {
            clustering_enabled  = var.clustering_enabled
            node_label_selector = var.k8s_node_label_selector
          }) : "",
          var.integrations.k8s_kubelet ? templatefile("${path.module}/templates/k8s_kubelet.river.tmpl", {
            clustering_enabled  = var.clustering_enabled
            node_label_selector = var.k8s_node_label_selector
          }) : "",
          var.integrations.k8s_mimir_rules ? file("${path.module}/templates/k8s_mimir_rules.river.tmpl") : "",
          var.integrations.k8s_pods ? templatefile("${path.module}/templates/k8s_pods.river.tmpl", {
            scrape_pods_global     = var.k8s_pods.scrape_pods_global
            scrape_pods_annotation = var.k8s_pods.scrape_pods_annotation
            label_drop_regex       = var.k8s_pods.label_drop_regex
            label_keep_regex       = var.k8s_pods.label_keep_regex
            clustering_enabled     = var.clustering_enabled
          }) : "",
          var.integrations.k8s_services ? templatefile("${path.module}/templates/k8s_services.river.tmpl", {
            clustering_enabled = var.clustering_enabled
          }) : "",
          var.integrations.node_exporter ? file("${path.module}/templates/node_exporter.river.tmpl") : "",
          var.integrations.aws_alb ? file("${path.module}/templates/aws_alb.river.tmpl") : "",
          var.integrations.aws_rds ? file("${path.module}/templates/aws_rds.river.tmpl") : "",
          var.integrations.aws_sqs ? file("${path.module}/templates/aws_sqs.river.tmpl") : "",
          var.integrations.aws_mq ? file("${path.module}/templates/aws_mq.river.tmpl") : "",
          var.integrations.aws_opensearch ? file("${path.module}/templates/aws_opensearch.river.tmpl") : "",
          var.integrations.remote_write_metrics ? templatefile("${path.module}/templates/remote_write_metrics.river.tmpl", {
            grafana_alloy_metrics_tenant       = var.metrics.tenant
            grafana_alloy_metrics_bearer_token = var.metrics.bearer_token
            grafana_alloy_metrics_username     = var.metrics.username
            grafana_alloy_metrics_password     = var.metrics.password
          }) : "",
          var.integrations.kafka_jmx_metrics ? templatefile("${path.module}/templates/kafka_jmx_metrics.river.tmpl", {
            addresses             = var.kafka_jmx_metrics.kafka_broker_list
            metrics_endpoint_path = var.kafka_jmx_metrics.metrics_endpoint_path
          }) : "",
          var.integrations.otel_collector ? templatefile("${path.module}/templates/otel_collector.river.tmpl", {
            otel_http_port                 = var.otel.http_port
            otel_grpc_port                 = var.otel.grpc_port
            otel_service_graphs_enabled    = var.otel.service_graphs_enabled
            otel_service_graphs_dimensions = var.otel.service_graphs_dimensions
            otel_span_metrics_enabled      = var.otel.span_metrics_enabled
            otel_span_metrics_dimensions   = var.otel.span_metrics_dimensions
            otel_tenant_id                 = var.otel.tenant_id
            otel_datadog_receiver_enabled  = var.otel.datadog_receiver_enabled
            otel_datadog_port              = var.otel.datadog_port
            otel_statsd_receiver_enabled   = var.otel.statsd_receiver_enabled
            otel_statsd_port               = var.otel.statsd_port
            otel_statsd_mapping_path       = local.statsd_mapping_enabled ? "/etc/alloy/${local.statsd_mapping_key}" : ""
            otel_bearer_token_enabled      = var.otel.bearer_token != null
            otel_logs_enabled              = var.otel.logs_enabled
            loki_auth_enabled              = var.loki.auth_enabled
            loki_remote_timeout            = var.loki.remote_timeout
          }) : "",
          var.integrations.loki_logs ? templatefile("${path.module}/templates/loki_pod_logs.river.tmpl", {
            scrape_pods_global     = var.loki.scrape_pods_global
            scrape_pods_annotation = var.loki.scrape_pods_annotation
            loki_auth_enabled      = var.loki.auth_enabled
            loki_tenant_id         = var.loki.tenant_id
            loki_remote_timeout    = var.loki.remote_timeout
            clustering_enabled     = var.clustering_enabled
            scrape_logs_method     = var.loki.scrape_logs_method
            process_stages         = trimspace(var.loki.process_stages)
          }) : "",
        ],
      ] : []),
      flatten(var.config),
    ))
    }, local.statsd_mapping_enabled ? {
    (local.statsd_mapping_key) = var.otel.statsd_mapping_config
  } : {})
}
