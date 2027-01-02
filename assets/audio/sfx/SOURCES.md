# Звуки (SFX)

Сгенерированы в ElevenLabs Sound Effects (eleven_text_to_sound_v2), 2026-12-10,
затем обрезаны (тишина в начале/конце), с плавным хвостом, нормализованы до −1 dBFS.
Бесплатный тариф ElevenLabs: для коммерческого релиза нужна платная подписка или указание источника — проверить перед выпуском.

## Голоса диалогов (voice_*.wav, моно, ~70–80 мс, основной тон ≈ A4 / 440 Гц)
- voice_square — квадратный «бип», нейтральный.
- voice_soft — мягкий округлый тон.
- voice_low — глухой, тяжёлый (основной тон ниже, ≈150 Гц, приглушён).

## События (вызываются через Audio.play_sfx_id)
door_knock, door_unbolt, door_open_heavy, door_creak, distant_bell,
pages_rustle, pages_throw, singer_note, singer_last_song, time_break,
archive_break, door_break, keeper_vanish, switch, wax_drop,
bell_break, hammer_slam, bell_toll.

## Враги (enemy_foe.gd: <kind>_windup / _attack / _death, drowned_rise)
acolyte_*, drowned_*, bell_bearer_*.

## Герой (пока не подключены в player.gd)
player_swing, player_jump, player_land, player_hurt.

## Синтезированные (процедурно, Python, 2026-12-11; тред аудита) — временные, можно заменить на ElevenLabs
- enemy_hit.wav — попадание по врагу (шумовой щелчок + низкий тон).
- enemy_hit_armor.wav — попадание по бронированному (колокол, колокононосец, Хранитель).
- wisp_death.wav — огонёк гаснет (шипение).

## ElevenLabs (eleven_text_to_sound_v2, 2026-12-12; тред аудита, бой с Певчим)
- singer_choir.ogg — призрачный хор нарастает («аах»): кольцо голоса, хоры отзываются.
- singer_chord.ogg — один мощный хоровой аккорд: крещендо, разрыв кольца.
