/// Number of operation rows displayed on one journal page.
#define COMMAND_TABLET_HISTORY_PAGE_SIZE 50

/datum/command_tablet_session
	/// Zero-based page of the active journal query.
	var/history_page = 0
	/// Optional operation type filter.
	var/history_type
	/// Optional department account filter.
	var/history_account
	/// Optional lower bound on the displayed round time (HH:MM).
	var/history_since
	/// Free text matched against the displayed operation details and identifiers.
	var/history_query
	/// Opening a specific order restricts the journal to its operation reference.
	var/history_reference
	/// Ordered identities and sizes of the ledgers the viewer can currently read.
	var/list/history_source_signature
	/// All visible entries indexed by display order, shared by successive queries.
	var/list/history_entries
	/// Whether the unfiltered entries contain monetary amounts or balances.
	var/history_has_money
	/// Filters used to build the current result.
	var/list/history_filters
	/// Chronological references to matching entries, newest first.
	var/list/history_matches
	/// Counts, options and the most recently requested slice for the current query.
	var/list/history_result

/** Release the previous viewer's journal selection and cached ledger references. */
/datum/command_tablet_session/proc/reset_history()
	history_page = 0
	history_type = null
	history_account = null
	history_since = null
	history_query = null
	history_reference = null
	history_source_signature = null
	history_entries = null
	history_has_money = FALSE
	history_filters = null
	history_matches = null
	history_result = null

/** Return one page from the append-only ledgers the viewer is currently allowed to read. */
/datum/command_tablet_session/proc/history_data(list/sources)
	var/list/signature = list()
	for(var/list/source as anything in sources)
		var/size = length(source)
		var/list/last_entry = size ? source[size] : null
		// A purchase adds its order reference to the ledger entry after the debit is recorded.
		signature += list(source, size, last_entry?["reference"])
	if(!compare_list(signature, history_source_signature))
		rebuild_history(sources)
		history_source_signature = signature
		history_filters = null
	var/list/filters = list(history_type, history_account, history_since, history_query, history_reference)
	if(!compare_list(filters, history_filters))
		filter_history()
		history_filters = filters
	var/match_count = length(history_matches)
	history_page = clamp(history_page, 0, max(0, round((match_count - 1) / COMMAND_TABLET_HISTORY_PAGE_SIZE)))
	if(isnull(history_result["historyPage"]) || history_result["historyPage"] != history_page)
		var/start = history_page * COMMAND_TABLET_HISTORY_PAGE_SIZE + 1
		history_result["history"] = history_matches.Copy(start, min(start + COMMAND_TABLET_HISTORY_PAGE_SIZE, match_count + 1))
		history_result["historyPage"] = history_page
	return history_result

/** Index by displayed minute so ties retain the original reverse ledger and entry order. */
/datum/command_tablet_session/proc/rebuild_history(list/sources)
	var/static/list/operation_names = list(
		"opening" = "Начальный баланс",
		"grant" = "Грант",
		"trade" = "Торговые поступления",
		"trade_bonus" = "Торговая надбавка",
		"contract" = "Экспедиционный контракт",
		"transfer" = "Перевод",
		"bonus" = "Премия",
		"salary" = "Зарплата",
		"admin" = "Корректировка баланса",
		"expense" = "Списание",
		"income" = "Поступление",
		"purchase" = "Закупка",
		"refund" = "Возврат",
		"reserve" = "Резервирование",
		"release" = "Освобождение резерва",
		"task" = "Поручение",
		"order" = "Заявка",
		"freeze" = "Блокировка планшета",
		"unfreeze" = "Разблокировка планшета",
		"open" = "Награда доступна",
		"new" = "Назначено",
		"working" = "В работе",
		"blocked" = "Есть препятствие",
		"review" = "На проверке",
		"paid" = "Награда выплачена",
		"rejected" = "Сдача отклонена",
		"closed" = "Закрыто",
		"canceled" = "Отменено",
	)
	var/list/by_minute = list()
	var/list/types_by_minute = list()
	var/list/minutes = list()
	var/has_accounts = FALSE
	history_has_money = FALSE
	for(var/source_index in length(sources) to 1 step -1)
		var/list/source = sources[source_index]
		for(var/index in length(source) to 1 step -1)
			var/list/entry = source[index]
			var/minute = entry["time"]
			var/list/bucket = by_minute[minute]
			if(!bucket)
				bucket = list()
				by_minute[minute] = bucket
				types_by_minute[minute] = list()
				minutes += minute
			bucket[++bucket.len] = entry
			var/event_type = entry["type"]
			var/list/minute_types = types_by_minute[minute]
			minute_types[event_type] ||= operation_names[event_type] || event_type
			has_accounts ||= !!entry["account"]
			history_has_money ||= !isnull(entry["amount"]) || !isnull(entry["balance"])

	sortTim(minutes, GLOBAL_PROC_REF(cmp_text_dsc))
	history_entries = list()
	var/list/types = list()
	for(var/minute in minutes)
		history_entries += by_minute[minute]
		types |= types_by_minute[minute]
	history_result = list(
		"historyTotal" = length(history_entries),
		"historyTypes" = types,
		"historyAccounts" = has_accounts,
	)

/** Apply a selection to the existing index; unfiltered views can slice the index directly. */
/datum/command_tablet_session/proc/filter_history()
	var/static/regex/clock_time = regex(@"^([01]\d|2[0-3]):[0-5]\d$")
	var/since = history_since && clock_time.Find(history_since) ? history_since : null
	var/search = LOWER_TEXT(trim(history_query || ""))
	var/account = history_result["historyAccounts"] && history_account
	history_result["historyPage"] = null
	if(!history_type && !account && !since && !search && !history_reference)
		history_matches = history_entries
		history_result["historyMoney"] = history_has_money
	else
		history_matches = list()
		var/list/types = history_result["historyTypes"]
		var/has_money = FALSE
		for(var/list/entry as anything in history_entries)
			if(since && sorttext(entry["time"], since) > 0)
				break
			var/event_type = entry["type"]
			if((history_type && history_type != event_type) || (account && account != entry["account"]))
				continue
			var/reference = entry["reference"] || (event_type == "purchase" && entry["id"])
			if(history_reference && history_reference != reference)
				continue
			if(search)
				var/details = "[entry["reason"]] [entry["actor"]] [entry["from"]] [entry["to"]] [entry["reference"]] [entry["id"]] [types[event_type]] [reference ? "№[reference]" : ""]"
				if(!findtextEx(LOWER_TEXT(details), search))
					continue
			history_matches[++history_matches.len] = entry
			has_money ||= !isnull(entry["amount"]) || !isnull(entry["balance"])
		history_result["historyMoney"] = has_money
	history_result["historyMatches"] = length(history_matches)

#undef COMMAND_TABLET_HISTORY_PAGE_SIZE
