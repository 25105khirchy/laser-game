# Neon Maze — La Nuit de l'Info 2026

لعبة متاهة **2.5D** للهواتف (Android / iOS): سباق مستمر ضد الوقت، أبواب مجهولة المحتوى، أربعة أنماط غرف، ولوحة ترتيب سحابية.
المحرك **Godot 4.4+ (GDScript)** مع واجهة العرض **Mobile**، والأصول من **Blender** بصيغة glTF 2.0 (`.glb`)، والخلفية السحابية **Supabase** (REST/PostgREST).


## Pour le jury (FR)

**Dédale emagresal of ze night** · thème du défi national : *le Musée des réussites de l'Humanité (2006-2046)*.
Le dédale est le musée de 2046 : le carrefour est le **Hall du musée**, les quatre salles sont ses **ailes** (Technologie, Santé, Espace, Énergie) et chaque porte franchie fait **retrouver une réussite** de l'Humanité (22 au total, de 2007 à 2046), comptée sur l'écran de fin.

- **Portes surprises** : effets cachés et changeants (commandes inversées, points inversés, téléportation, tirs différents, sons surprenants, gel…), **combos** déclenchés par une séquence de portes.
- **Raccourcis** : murs destructibles au laser (tirer sur un mur solide coûte du temps), bombes.
- **Contre la montre**, bots qui se déplacent et tirent, 4 types de salles, 8 énigmes.
- **Classements** par score, portes franchies, tirs, clics et temps (serveur Supabase prêt dans `backend/`, classement local hors ligne).
- **Personnage** : Livay, modélisé et animé dans Blender (repos, course, bras tendu pendant le tir), avec un halo néon pour rester visible.
- **Son** : musique maure et effets générés, libres de droits. Jouable au clavier ou au tactile.

---

## 1. التشغيل السريع

1. افتح المجلد في Godot 4.4 أو أحدث (`project.godot`).
2. شغّل المشروع (F5). على الحاسوب: **WASD** للحركة، **Space** للإطلاق، **E** للقنبلة، **Q** للقدرة الخاصة، والفأرة تحاكي اللمس.
3. الأصول مولَّدة ومستوردة مسبقاً في `assets/models/` (26 ملف `.glb`، أنتجها Blender 5.3). لإعادة توليدها:
   `"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" -b --factory-startup -P tools/blender/generate_placeholders.py -- assets/models`
4. (اختياري) فعّل السحابة: نفّذ `backend/supabase_schema.sql` في Supabase ثم املأ `scripts/autoload/cloud_config.gd`.
   بدون ذلك تعمل اللعبة **دون اتصال** مع لوحة ترتيب محلية.
5. الاختبارات (تم التحقق منها على Godot 4.6.1):
   - الاستيراد أولاً: `godot --headless --path . --import`
   - المنطق (~6400 تحقق: المسار المضمون، منع التكرار، النقاط، التأثيرات، الـ Combos): `godot --headless --path . -s res://tests/test_runner.gd`
   - جولة لعب آلية داخل اللعبة الحقيقية (الغرف الأربع، الليزر، القنابل، تزامن القنبلة مع المتاهة المتغيرة، التأثيرات الستة، القدرات الثلاث، Combo WARP، شاشة النهاية والترتيب): `godot --headless --path . res://tests/smoke_test.tscn`
   - لقطات شاشة آلية (بنافذة، دون headless): `godot --path . res://tests/screenshots.tscn` وتُحفظ في `user://screenshots/`
   - ملاحظة: الثابت `C` في السكربتات يُعرَّف بـ `preload("res://scripts/core/game_config.gd")` لأن `const C := GameConfig` يرفضه Godot 4.6.

> اللعبة قابلة للعب **قبل** وجود أي أصل من Blender: كل نموذج ناقص يُستبدل بشكل بدائي نيون.

---

## 2. هيكل الملفات

```
project.godot                 إعدادات (Mobile renderer، اتجاه أفقي، autoloads)
scenes/main.tscn              المشهد الوحيد: يبني كل شيء بالكود
scripts/
  autoload/
    game_state.gd             مصدر الحقيقة: النقاط، الصحة، المؤقت، الرموز، القدرة
    player_input.gd           دمج اللمس + لوحة المفاتيح + عدّاد النقرات
    audio_manager.gd          صوت مولَّد بالكامل (موسيقى + مؤثرات) حر الحقوق
    cloud_service.gd          HTTPRequest → Supabase، طابور دون اتصال، ترتيب محلي
    cloud_config.gd           عنوان Supabase والمفتاح anon
  core/
    game_config.gd            كل ثوابت التوازن (أوقات، نقاط، صعوبة، ألوان)
    main.gd                   الحلقة: مفترق → غرفة → مفترق … → نهاية → ترتيب
    camera_rig.gd             كاميرا 2.5D تتبع اللاعب (مائلة / علوية)
    asset_lib.gd              تحميل .glb مع بديل بدائي + مواد النيون
    fx.gd                     جسيمات وانفجارات مسقوفة العدد (60 FPS)
  maze/
    maze_grid.gd              توليد المتاهة (backtracker) + BFS + تحويل شبكة↔عالم
    maze_builder.gd           بناء الجدران (MultiMesh + جسم تصادم واحد)
    shift_tile.gd             بلاطة متحركة للمتاهة المتغيرة
  rooms/
    room_base.gd              أساس الغرف: مؤقت، باب خروج، كرة +، قنابل، أعداء
    puzzle_room.gd            1. متاهة الألغاز (8 ألغاز متنوعة)
    enemy_room.gd             2. غرفة الأعداء
    shifting_maze_room.gd     3. المتاهة المتغيرة كل 7 ثوانٍ
    badge_room.gd             4. غرفة الشارات (صعوبة ثابتة)
    crossroads.gd             المفترق: 3 أبواب مجهولة
    door_director.gd          اختيار الأبواب + منع التكرار المتتالي + الرموز
  entities/                   player, enemy (+ bot tireur), projectile, bomb, destructible_wall, door,
                              badge_target, plus_orb, puzzle_button
  ui/                         hud, minimap, virtual_joystick, touch_button, start_screen,
                              leaderboard_screen, game_over_screen, pause_menu, ui_theme
shaders/neon_grid.gdshader    أرضية داكنة بشبكة نيون (رخيصة جداً)
backend/supabase_schema.sql   الجدول + RLS + العرض leaderboard + دالة submit_score
tools/blender/                سكربت توليد الأصول الأولية وتصديرها .glb
docs/BLENDER_ASSETS.md        قائمة الأصول المطلوبة ومواصفاتها
tests/test_runner.gd          اختبارات بلا واجهة (مسار مضمون، منع التكرار، النقاط)
```

---

## 3. شجرة المشاهد (Scene Tree) أثناء التشغيل

```
Main (Node)                                   main.gd
├── WorldEnvironment                          خلفية داكنة + Glow (نيون)
├── DirectionalLight3D                        خافت، دون ظلال (توفير البطارية)
├── World (Node3D)
│   ├── Player (CharacterBody3D)              player.gd — يبقى بين الغرف
│   │   ├── CollisionShape3D (Capsule)
│   │   ├── player.glb | شكل بديل
│   │   └── Beam (MeshInstance3D)             شعاع الليزر
│   ├── CameraRig (Node3D) → Camera3D         camera_rig.gd
│   └── [غرفة واحدة نشطة في كل لحظة]
│       ├── Crossroads (Node3D)               crossroads.gd
│       │   ├── Floor + Walls_boundary (MultiMesh + StaticBody3D)
│       │   └── Door ×3 (Area3D)              door.gd (+ رمز اختياري)
│       └── <PuzzleRoom|EnemyRoom|ShiftingMazeRoom|BadgeRoom> (Node3D)
│           ├── Floor (MeshInstance3D + neon_grid shader)
│           ├── Walls_solid_wall (StaticBody3D, CollisionShape3D/بلاطة)
│           ├── MultiMeshInstance3D            كل الجدران الصلبة = draw call واحد
│           ├── DestructibleWall ×n (StaticBody3D) | ShiftTile ×n (المتاهة المتغيرة)
│           ├── Door (خروج، Area3D)
│           ├── Enemy ×n (CharacterBody3D) | PuzzleButton ×n | BadgeTarget
│           ├── Bomb ×n (Node3D + Area3D)
│           └── PlusOrb (Area3D)               يظهر عند ≤ 5 ث
├── Hud (CanvasLayer 5)                        hud.gd
│   ├── شريط علوي: HP، المستوى، المؤقت، التأثيرات، عدّاد الجدران، النقاط، إيقاف مؤقت
│   ├── VirtualJoystick (يسار، ديناميكي، multi-touch)
│   └── TouchButton: FEU / BOMBE / SPÉ (يمين)
└── UI (CanvasLayer 10, PROCESS_MODE_ALWAYS)
    ├── StartScreen (pseudo)
    ├── LeaderboardScreen (Classements + Rejouer)
    ├── GameOverScreen
    └── PauseMenu
Autoloads: GameState · AudioManager · PlayerInput · CloudService
```

**لماذا تُبنى المشاهد بالكود؟** ليعمل المشروع فوراً دون ملفات `.tscn` يدوية هشة، ولأن كل غرفة تُولَّد إجرائياً أصلاً. كل سكربت `class_name` يعادل مشهداً: يمكن للمصمم لاحقاً إنشاء `player.tscn` يدوياً وإسناد السكربت نفسه إليه دون تغيير المنطق.

---

## 4. تغطية المتطلبات ← أين تجدها في الكود

| المتطلب | التنفيذ |
|---|---|
| خسارة فورية عند `Timer <= 0` أو `HP <= 0` | `GameState._process()` و`damage()` ← `end_run()` |
| مفترق بأبواب مجهولة | `Crossroads` + `Door` (لوح موحد اللون مع "?")، والخيار `REVEAL_TYPES` للتصحيح فقط |
| منع تكرار نوع الغرفة مباشرة | `DoorDirector.make_choices(last_type)` يحذف آخر نوع منجز؛ يُختبر 1000 مرة في `tests/` |
| متاهة الألغاز | `PuzzleRoom`: **8 ألغاز**، ولا يتكرر اللغز نفسه قبل 4 غرف. ذكاء: الترتيب، الحساب، المتتالية، المضاعفات. ملاحظة: الدخيل، لون الحبر. ذاكرة: تسلسل الألوان، الكلمات. القيم تتغير في كل مرة، والخطأ يكلف ‎-3 ث، والحل ممكن دائماً |
| غرفة الأعداء | `EnemyRoom`: هزيمة الكل تفتح الباب؛ السرعة = ثوانٍ متبقية أكثر = نقاط أكثر |
| متاهة تتغير كل 7 ث مع مسار مضمون | `ShiftingMazeRoom`: متاهة مثالية جديدة + فتحات إضافية فقط ⇒ اتصال مضمون رياضياً + تحقق BFS؛ تحريك سلس (Tween) وإنذار أرضي قبل ثانية |
| أعداء ضعفاء يبطئون | `Enemy.make("weak")`: إبطاء 50% لمدة ثانيتين، يحتاج 1.6 ث من الليزر |
| غرفة الشارات (2.5 ث لكل شارة، صعوبة ثابتة) | `BadgeRoom`: ساحة ثابتة 7×5، وقت ثابت 35 ث، 6 إصابات تفتح الباب |
| رمز العكس +3 / ساعة الرمل +4 / الجمجمة +6 / النجمة | `GameState.apply_symbol()`؛ الجمجمة = 1 HP/ث لمدة 5 ث (قابل للنجاة) |
| النجمة | تفتح القدرة التالية: TP ثم ARME ثم ÉQUIP. بعدها تعطي مكافأة مخزنة `GameState.ability` + زر SPÉ: تسريع / قنبلتان إضافيتان / +4 HP / ليزر ×2 |
| القنبلة: 3 ث وابتعاد عن `Area3D` | `Bomb`: حلقة أرضية تُظهر نطاق الخطر، 3 HP ضرر إن بقيت داخله |
| تزامن القنبلة مع المتاهة المتغيرة | (1) خلية القنبلة محمية لا يرتفع فيها جدار، (2) يُؤجَّل التغيير إذا كان الانفجار ضمن ±0.4 ث منه، (3) تنتظر القنبلة إطارين فيزيائيين قبل قراءة التداخلات ولا تدمر إلا البلاطات المرتفعة فعلاً |
| إطلاق النار 5 ث لكسر الجدار | ليزر مستمر؛ `DestructibleWall.progress` يتراكم (ويتراجع إذا توقفت) حتى 5 ث |
| خصم وقت عند استهداف جدار صلب | ليزر: ‎-3 ث فوراً ثم كل ثانية يبقى فيها عليه؛ قنبلة لم تكسر شيئاً ولم تصب عدواً قرب جدار صلب: ‎-3 ث |
| النقاط `10 + ثوانٍ × 2` | `GameState.complete_room()` (الثواني المتبقية مقرّبة للأسفل) |
| كرة `+` في آخر 5 ث مع الضريبة | `RoomBase._spawn_plus_orb()` على مسار الخروج؛ `plus_taken` يلغي تحويل الثواني إلى نقاط |
| صعوبة متدرجة بلا حد مع سقف للأداء | `GameConfig`: مستوى = 1 + نقاط/60؛ حجم المتاهة ≤ 11×9، أعداء ≤ 10، انفجارات متزامنة ≤ 6 |
| وقت أطول مع الصعوبة (40 → 50 ث) | `GameConfig.room_time()`، باستثناء غرفة الشارات |
| هوية نيون/ليزر داكنة | خلفية `#05070c` + أخضر/ذهبي/أحمر نيون (مستوحاة من الألوان الوطنية)، Glow، أرضية بشبكة shader |
| Pseudo + Classements + Rejouer | `StartScreen` (تحقق 2–16 حرفاً)، `LeaderboardScreen` (ترتيب حسب النقاط/الأبواب/الوقت/الطلقات، تحديث كل 10 ث) |
| الاتصال السحابي عبر `HTTPRequest` | `CloudService`: RPC `submit_score` + GET `leaderboard`، طابور إعادة إرسال عند انقطاع الشبكة |

### 4.ب المطابقة مع النص الرسمي للتحدي (Lasergame Evolution، عبر Lycée Louise Michel)

| ما يطلبه النص | التنفيذ |
|---|---|
| كل باب قد يغيّر كل شيء: ربح نقاط، تأثير جديد، فقدان التحكم | 6 تأثيرات للأبواب في `GameConfig.DoorSymbol` تطبّقها `GameState.apply_symbol()`: العكس، ساعة الرمل، الجمجمة، النجمة، الأصوات، فقدان التحكم |
| أوامر معكوسة / أصوات مفاجئة / **طلقات مختلفة** / **انتقال آني** / **إكسسوارات** | `REVERSE` و`SOUND` (موسيقى مبطّأة وأصوات غريبة) و`SCRAMBLE` أبواب. أما **الانتقال الآني والأسلحة والإكسسوارات** فهي **قدرات للاعب** (`GameConfig.Power`) يستعملها متى شاء بأزرار TP / ARME / ÉQUIP، مع وقت إعادة شحن. تُفتح بالترتيب عند كل باب نجمة: الانتقال (قفزة 3 خانات للأمام عبر الجدران، شحن 10 ث)، ثم السلاح (ثلاثي ثم خارق ثم قصير ×2.5 بالتناوب، 8 ث، شحن 16 ث)، ثم الإكسسوار (درع ثم أحذية ثم منظار بالتناوب، 6 ث، شحن 15 ث). بعد فتح الثلاث تعطي النجمة مكافأة SPÉ. **النقاط المعكوسة حُذفت بقرار تصميم** |
| "أحياناً لا يكشف مظهر الباب شيئاً" | أبواب **بتأثير مخفي**: مطابقة بصرياً لباب بلا تأثير ("?")، بنسبة 20% من الأبواب ذات التأثير |
| "قد يكون للباب عدة تأثيرات عبر الزمن" | أبواب **متغيرة**: يتبدل الرمز كل ثانيتين ويومض قبل التغيير، ويُطبَّق التأثير الظاهر لحظة العبور |
| "تسلسل أبواب محددة يطلق تأثيراً خاصاً" | **Combos سرية** في `GameConfig.COMBOS`: JACKPOT (ساعة رمل ثم جمجمة ثم نجمة: +50)، MIROIR (عكس ثم فقدان التحكم: يلغي الاثنين و+20)، WARP (أصوات ثم عكس: الظهور قرب المخرج)، ARSENAL (نجمتان متتاليتان: إعادة شحن كل القدرات + قنابل كاملة + ليزر ×2). عدد الـ Combos المكتشفة يظهر في شاشة النهاية |
| متاهة 2D أو **"3D مع خريطة"** | `ui/minimap.gd`: خريطة حية تقرأ الشبكة مباشرة، فتتبع المتاهة المتغيرة والجدران المكسورة والأعداء والقنابل والمخرج |
| كسر الجدران القابلة للكسر لاختصار الطريق، وخسارة وقت إن لم تكن قابلة للكسر | منفّذ سابقاً (ليزر 5 ث أو قنبلة 3 ث، وخصم ‎-3 ث على الجدار الصلب) |
| **بوتات تتحرك وتطلق النار عليك** | `Enemy.make("shooter")` و`entities/projectile.gd`: يتوقف البوت حين يكون اللاعب في مداه ومرئياً له ويطلق قذائف بطيئة يمكن تفاديها. يظهر في غرفة الأعداء من المستوى 2، وفي متاهة الألغاز من المستوى 4 |
| ترتيب حسب النقاط وعدد الأبواب و**عدد النقرات** ومعايير أخرى | أعمدة وترتيب: SCORE / PORTES / TEMPS / TIRS / **CLICS** (كل لمسة للشاشة أو ضغطة زر أثناء اللعب) |
| موسيقى تصويرية حرة الحقوق | `autoload/audio_manager.gd`: **كل الأصوات مولّدة رياضياً** أثناء التشغيل (موسيقى بطابع موريتاني: تيدينيت بمقام "لكحال" مع زخارف، وآردين، وطبل بإيقاع 12/8، وتصفيق، بطول 14.4 ث وتُولَّد في خيط منفصل؛ و15 مؤثراً صوتياً)، فلا يوجد أي ملف صوتي ولا أي مشكلة حقوق |
| إكسسوارات (قدرة ÉQUIP) | درع (يصد ضربة واحدة، لكن ليس الجمجمة)، أحذية (سرعة +40%)، منظار (مدى ×1.4 وتصويب أوسع). كل منها لمدة 6 ث، وهو ظاهر على الشخصية |
| (اختياري) لعب جماعي عبر socket.io ووضع مشاهد | **غير منفّذ**: يحتاج خادم relay (Node.js + socket.io) واتصال `WebSocketPeer` من Godot. نقطة البداية المقترحة: بث `GameState.get_run_summary()` وموقع اللاعب كل 200 مللي ثانية إلى غرفة socket.io يقرأها عارض ويب |
| (اختياري) أنماط لعب إضافية | غير منفّذ. أسهل توسعة: نمط "Chaos" يرفع `SYMBOL_CHANCE` إلى 1 ويجعل كل الأبواب متغيرة |

---

## 5. الخلفية السحابية (Supabase)

1. أنشئ مشروع Supabase ثم نفّذ `backend/supabase_schema.sql` في SQL Editor.
2. انسخ `Project URL` و`anon public key` إلى `scripts/autoload/cloud_config.gd`.
3. الأمان: لا يكتب العميل في الجدول مباشرة. الدالة `submit_score` (security definer) تتحقق من:
   صيغة الاسم، `rooms ≤ doors`، `score ≤ doors × 120` (الحد الأقصى النظري حسب قواعد اللعبة)، زمن معقول، ومعدل إرسال واحد كل 10 ث لكل اسم.
   القراءة عامة عبر RLS. **لا تضع أبداً مفتاح `service_role` في العميل.**
4. "الزمن الحقيقي": الشاشة تحدّث نفسها كل 10 ث (polling). لدفع فوري، فعّل Supabase Realtime (السطر المعلّق في نهاية ملف SQL) واشترك عبر `WebSocketPeer`.

بديل Firebase: يكفي استبدال `_request()` ومسارات `CloudService` بـ Firestore REST (`/v1/projects/<id>/databases/(default)/documents/scores`) مع Cloud Function للتحقق.

---

## 6. التصدير للهاتف

- **Android:** Project → Install Android Build Template، ثم Export مع ARM64 فقط، `ETC2/ASTC` مفعّل (موجود في الإعدادات)، وصلاحية `INTERNET` (ضرورية لـ HTTPRequest).
- **iOS:** Export من macOS مع Xcode، والواجهة Mobile مدعومة (Metal/MoltenVK).
- الإعدادات الجاهزة: اتجاه أفقي حسّاس (`sensor_landscape`)، `keep_screen_on`، `canvas_items` + `expand` لكل نسب الشاشات.
- إيقاف مؤقت تلقائي عند خروج التطبيق للخلفية (`NOTIFICATION_APPLICATION_PAUSED`).

### ميزانية 60 FPS
الجدران الصلبة = draw call واحد (MultiMesh)، لا ظلال ديناميكية، مواد Emission + Glow بدل الأضواء النقطية، جسيمات CPU قصيرة ومسقوفة، أعداء ≤ 10 بمسار BFS يُعاد حسابه كل 0.4 ث فقط (على شبكة ≤ 23×19).

---

## 7. نقاط التوسعة

- **نوع غرفة جديد:** أضف قيمة في `GameConfig.RoomType`، ثم صنفاً يرث `RoomBase` ويعيد تعريف `_build()`، ثم سطراً في `main._load_room()`. يطبّق `DoorDirector` منع التكرار تلقائياً.
- **رمز باب جديد:** أضفه في `DoorSymbol` و`SYMBOL_POINTS` و`SYMBOL_WEIGHTS` و`GameState.apply_symbol()`، ونموذجه `symbol_<name>.glb`.
- **ضبط التوازن:** كل الأرقام في `scripts/core/game_config.gd`.
- **أصوات:** نقاط الربط الطبيعية هي إشارات `GameState` (`notify` و`hp_changed` و`plus_orb_taken`) وإشارات `exploded` و`died` و`hit`.
