/client
	/// Показывает общий запуск NT/OS один раз за подключение.
	var/has_started_neural_os = FALSE

/datum/tgui
	/// Идентификатор запуска, выданный первому окну NT/OS клиента.
	var/neural_startup_id

/** Отдаёт запуск первому окну NT/OS, включая приложения на КПК. */
/datum/tgui/proc/neural_os_startup()
	var/client/client = user.client
	if(client.has_started_neural_os)
		return neural_startup_id
	if(uses_neural_shell())
		client.has_started_neural_os = TRUE
		neural_startup_id = "[REF(src)]-[world.realtime]"
		return neural_startup_id

/** Определяет окна с общей оболочкой NT/OS. */
/datum/tgui/proc/uses_neural_shell()
	var/static/list/neural_interfaces = list(
		"AiControlPanel", "AiDashboard", "AiLaws", "AiOverclocking", "AiResources",
		"AiRestorer", "AiServerConsole", "AiServerModule", "Intellicard",
		"NtosAiRestorer", "NtosNeuralService",
	)
	return interface in neural_interfaces
