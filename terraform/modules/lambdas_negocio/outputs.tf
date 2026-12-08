output "funciones" {
  description = "Nombre, ARN y ARN de invocación de cada Lambda de negocio, por nombre"
  value = merge(
    { for k, m in module.modulo : k => { nombre = m.function_name, arn = m.function_arn, invoke_arn = m.invoke_arn } },
    { "lectura-config" = {
      nombre     = module.lectura_config.function_name
      arn        = module.lectura_config.function_arn
      invoke_arn = module.lectura_config.invoke_arn
    } },
  )
}
