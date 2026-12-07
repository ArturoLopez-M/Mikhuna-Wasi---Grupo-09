ambiente   = "dev"
vpc_cidr   = "10.10.0.0/16"
account_id = "357059693395"

aurora_acu_min          = 0.5
aurora_acu_max          = 2
aurora_con_lector       = false
elasticache_tipo_nodo   = "cache.t4g.micro"
elasticache_con_replica = false

api_limite_por_segundo = 50
api_limite_rafaga      = 100

cloudfront_clase_de_precio = "PriceClass_100"

respaldo_completo              = false
respaldo_retencion_diaria_dias = 7
