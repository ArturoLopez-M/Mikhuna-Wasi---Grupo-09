ambiente   = "prod"
vpc_cidr   = "10.30.0.0/16"
account_id = "357059693395"

aurora_acu_min          = 2
aurora_acu_max          = 16
aurora_con_lector       = true
elasticache_tipo_nodo   = "cache.t4g.small"
elasticache_con_replica = true

api_limite_por_segundo = 500
api_limite_rafaga      = 1000

cloudfront_clase_de_precio = "PriceClass_All"

respaldo_completo              = true
respaldo_retencion_diaria_dias = 30
