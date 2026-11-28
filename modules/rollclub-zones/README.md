# Зони доставки RollClub

Дополнение обслуживает карту зон и таблицу кухонь RollClub.

- хранит пользовательские файлы в `%LOCALAPPDATA%\Programs\RollHelper\UserData\rollclub`;
- автоматически обновляет карту зон (`zones.kml` и `zones_map.ini`) из Google My Maps раз в 24 часа и при старте RollClub через `sync_rollclub_zones.py`;
- позволяет вручную нажать «Оновити карту з Google» или загрузить локальный `zones.kml`;
- даёт быстрый доступ к папке зон;
- синхронизирует `RkKitchens.ini` из Google Sheet через штатный скрипт RollClub;
- не включается в базовый MVP RollClub и обновляется отдельно.

После установки дополнения перезапустите RollClub, чтобы базовый пульт увидел модуль.
