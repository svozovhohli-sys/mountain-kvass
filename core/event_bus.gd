extends Node
## Шина сигналов (autoload `EventBus`).
## Визуалы и UI подписываются на изменения, а не опрашивают WorldState каждый кадр.

## Любая успешная мутация WorldState. topic = имя intent'а ("add_item", "toggle_radio", ...).
signal state_changed(topic: String)
signal money_changed(new_money: int, debt: int)
signal day_changed(day: int, time_of_day: float)
signal inventory_changed()
signal plot_changed(plot_id: String)
signal station_changed(station_id: String)
signal radio_changed(is_on: bool, track_index: int)
signal blueprint_unlocked(machine_id: String)
signal machine_crafted(machine_id: String)
signal quest_updated(step_id: String, text: String)
signal label_saved(label_id: String)
signal notification(text: String)
## Заказы долины обновились: сгенерированы, сданы или истекли.
signal contracts_changed()
## Заказ сдан: id и выплаченная награда. Сюжет благодарит за первый заказ.
signal contract_completed(contract_id: String, reward: int)
## Экспортные заказы города обновились: сгенерированы, сданы или истекли.
signal export_changed()
## Долг закрыт и ждёт финального выбора (HUD открывает экран концовок).
signal ending_ready()
## Игрок выбрал концовку и остался в долине (freeplay) или начал заново.
signal ending_chosen(ending_id: String)
## Сейв успешно загружен: визуалы перечитывают WorldState и заново оценивают сюжет.
signal game_loaded()
