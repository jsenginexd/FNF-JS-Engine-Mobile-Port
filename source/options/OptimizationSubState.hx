package options;

class OptimizationSubState extends BaseOptionsMenu
{
  public function new()
  {
    title = 'Optimization';
    rpcTitle = 'Optimization Settings Menu'; // for Discord Rich Presence

    // I'd suggest using "Chars & BG" as an example for making your own option since it is the simplest here
    final option:Option = new Option('Chars & BG', // Name
      'If unchecked, gameplay will only show the HUD.', // Description
      'charsAndBG', // Save data variable name
      'bool', // Variable type
      true); // Default value
    addOption(option);

    final option:Option = new Option('Enable GC',
      "If checked, then the game will be allowed to garbage collect, reducing RAM usage I suppose.\nIf you experience memory leaks, turn this on, and\nif you experience lag with it on then turn it off.",
      'enableGC', 'bool', true);
    addOption(option);

    final option:Option = new Option('Smooth Note Textures',
      'Uses linear GPU sampling for regular note skins and receptors while keeping the original full-resolution note atlas. Pixel-art stages stay crisp.',
      'smoothNotes', 'bool', true);
    addOption(option);

    final option:Option = new Option('Motion Blur Quality',
      'Performance uses 3 shader samples, Balanced uses 5, and Quality uses 9. Fewer samples reduce GPU work without disabling Motion Blur.',
      'motionBlurQuality', 'string', #if mobile 'Performance' #else 'Quality' #end,
      ['Performance', 'Balanced', 'Quality']);
    addOption(option);

    final option:Option = new Option('Stage Texture Saver',
      'Reduces selected stage, background and effect textures to 70% before GPU upload. Note skins remain full resolution. Restart or reload the stage after changing this.',
      'reduceBackgroundTextures', 'bool', #if mobile true #else false #end);
    addOption(option);

    final option:Option = new Option('Light Opponent Strums', "If this is unchecked, the Opponent strums won't light up when the Opponent hits a note.",
      'opponentLightStrum', 'bool', true);
    addOption(option);

    final option:Option = new Option('Light Botplay Strums', "If this is unchecked, the Player strums won't light when Botplay is active.", 'botLightStrum',
      'bool', true);
    addOption(option);

    final option:Option = new Option('Light Player Strums', "If this is unchecked, then uh.. the player strums won't light up.\nit's as simple as that.",
      'playerLightStrum', 'bool', true);
    addOption(option);

    final option:Option = new Option('Show Ratings', "If unchecked, the game will not show a rating sprite when hitting a note.", 'ratingPopups', 'bool', true);
    addOption(option);

    final option:Option = new Option('Show Combo Numbers', "If unchecked, the game will not show combo numbers when hitting a note.", 'comboPopups', 'bool',
      true);
    addOption(option);

    final option:Option = new Option('Show MS Popup', "If checked, hitting a note will also show how late/early you hit it.", 'showMS', 'bool', false);
    addOption(option);

    final option:Option = new Option('Disable onSpawnNote Lua Calls',
      "If checked, the game will not call onSpawnNote when a note is spawned.\nIf you have a script that uses that, maybe leave it on.", 'noSpawnFunc',
      'bool', false);
    addOption(option);

    final option:Option = new Option('Disable Hit Lua Calls', "If checked, the game will not call note hit functions when a note is hit.", 'noHitFuncs',
      'bool', false);
    addOption(option);

    final option:Option = new Option('Disable Skip Lua Calls', "If checked, the game will not call note hit functions for skipped notes.", 'noSkipFuncs',
      'bool', false);
    addOption(option);

    final option:Option = new Option('Even LESS Botplay Lag', "On mobile this is enabled by default. During BotPlay, keeps hit sounds, notes, receptors and character animations but skips rating popups, note splashes and hit-image overlays to reduce per-note visual allocations.", 'lessBotLag', 'bool', #if mobile true #else false #end);
    addOption(option);

    final option:Option = new Option('Max Active Splash Pool',
      'Caps the reusable note-splash and sustain-splash sprites created for a song. Lower values limit retained effect objects during dense charts. This does not limit, hide, resize or reduce note textures. Applied when the next song starts.',
      'maxSplashLimit', 'int', #if mobile 8 #else 16 #end);
    option.scrollSpeed = 12;
    option.minValue = 2;
    option.maxValue = 64;
    option.changeValue = 2;
    option.displayFormat = '%v Effects';
    addOption(option);

    final option:Option = new Option('Fast Mobile Note Updates',
      'Uses compact active-note arrays instead of generic Flixel group traversal on mobile. Keeps every note and hit check. Applied when the next song starts.',
      'fastMobileNoteUpdates', 'bool', #if mobile true #else false #end);
    addOption(option);

    final option:Option = new Option('Adaptive Note Sorting',
      'Sorts large charts less often when note membership changes are rare: every 4 frames above 400 notes and every 8 above 2,000. Turn off for a sort every frame.',
      'adaptiveNoteSorting', 'bool', true);
    addOption(option);

    final option:Option = new Option('Cache Sustain Scale',
      'Reuses sustain scale calculations until BPM, scroll speed, skin scale or sustain type changes. Disable only for troubleshooting.',
      'cacheSustainScale', 'bool', true);
    addOption(option);

    final option:Option = new Option('Cache Sustain Clipping',
      'Skips repeated frame clipping when a sustain has the same frame and clip rectangle as the previous update.',
      'cacheSustainClipping', 'bool', true);
    addOption(option);

    final option:Option = new Option('Cache Note Hit Windows',
      'Reuses early/late hit-window multiplications while timing preferences stay unchanged. Hit timing comparisons remain the same.',
      'cacheNoteHitWindows', 'bool', true);
    addOption(option);

    final option:Option = new Option('Cache Note Distance',
      'Caches the song-speed multiplier used for note movement. Disable only to compare the original uncached calculation.',
      'cacheNoteDistance', 'bool', true);
    addOption(option);

    final option:Option = new Option('Cache Note Transforms',
      'Avoids rewriting identical note X/Y coordinates when the target transform has not changed. Notes still move every frame when needed.',
      'cacheNoteTransforms', 'bool', true);
    addOption(option);

    final option:Option = new Option('Cache Sustain Hitbox',
      'Rebuilds sustain hitboxes only when frame dimensions or scale change, reducing repeated CPU work.',
      'cacheSustainHitbox', 'bool', true);
    addOption(option);

    final option:Option = new Option('Batched Botplay Skips',
      'Uses the existing callback-safe batch path for ordinary overdue Botplay notes. Special note types and Lua charts keep the normal path.',
      'batchBotplaySkips', 'bool', #if mobile true #else false #end);
    addOption(option);

    final option:Option = new Option('Experimental Mobile Note Render Loop',
      'Reserved for a future indexed renderer. The current build deliberately uses Flixel native draw() to protect note visibility and camera routing; this switch has no active rendering effect yet.',
      'fastMobileNoteRenderLoop', 'bool', false);
    addOption(option);

    // 35 additional quick-access performance controls. These reuse existing
    // ClientPrefs fields and their established runtime handlers; they do not
    // create duplicate state or alter chart notes, note frames, or note textures.
    addOption(new Option('Low Quality Rendering',
      'Reduces optional stage detail. Note sprites, note count, sustain pieces and note animation frames are unchanged.',
      'lowQuality', 'bool', false));
    addOption(new Option('Global Anti-Aliasing',
      'Disable global edge smoothing to reduce GPU sampling work. Smooth Note Textures remains a separate note-specific setting.',
      'globalAntialiasing', 'bool', true));
    addOption(new Option('General Shaders',
      'Turns off general shader effects. This is separate from the note RGB color shader setting.',
      'shaders', 'bool', true));
    addOption(new Option('Motion Blur',
      'Enables or disables the motion-blur post effect. Disabling it reduces post-processing work.',
      'motionBlur', 'bool', false));
    addOption(new Option('GPU Texture Cache',
      'Uses the engine GPU texture cache when supported. Keep enabled on mobile unless testing a graphics issue.',
      'cacheOnGPU', 'bool', #if mobile true #else false #end));
    addOption(new Option('Dynamic Note Spawn Window',
      'Allows the engine to adjust the note spawn lead window. It does not discard chart notes or change hit timing.',
      'dynamicSpawnTime', 'bool', false));
    addOption(new Option('Player Note Splashes',
      'Enables or disables player hit-splash effects. Notes and their animation frames are not affected.',
      'noteSplashes', 'bool', true));
    addOption(new Option('Opponent Note Splashes',
      'Enables or disables opponent hit-splash effects. Notes and their animation frames are not affected.',
      'oppNoteSplashes', 'bool', true));
    addOption(new Option('Note RGB Color Shader',
      'Enables or disables RGB note coloring. Smooth note sampling and the original note atlas remain independent.',
      'enableColorShader', 'bool', true));
    addOption(new Option('Simple Rating Popups',
      'Uses the simpler rating-popup style to reduce extra popup work.',
      'simplePopups', 'bool', false));
    addOption(new Option('Hide HUD',
      'Hides the HUD to reduce additional interface drawing. Gameplay notes and receptors remain visible.',
      'hideHud', 'bool', false));
    addOption(new Option('Show NPS Counter',
      'Displays notes per second. Disable the counter to remove its recurring interface updates.',
      'showNPS', 'bool', true));
    addOption(new Option('Show Combo Information',
      'Displays combo information. Disable it to reduce recurring interface updates.',
      'showComboInfo', 'bool', true));
    addOption(new Option('Miss Rating Popup',
      'Displays a rating popup after a miss. Disable it to reduce popup creation.',
      'missRating', 'bool', false));
    addOption(new Option('Smooth Health Bar',
      'Animates health-bar changes smoothly. Disable it to avoid the extra interpolation work.',
      'smoothHealth', 'bool', true));
    addOption(new Option('Smooth HP Bug Fix',
      'Toggles the existing smooth-health compatibility behavior. Change only if you are comparing health-bar behavior.',
      'smoothHPBug', 'bool', false));
    addOption(new Option('Flashing Effects',
      'Allows flashing visual effects. Disabling flashing can reduce some visual effect work.',
      'flashing', 'bool', true));
    addOption(new Option('Camera Beat Zooms',
      'Enables camera zoom pulses on beats. Disable to remove those camera effects.',
      'camZooms', 'bool', true));
    addOption(new Option('Score Text Zoom',
      'Enables the score-text zoom animation after hits. Disable to reduce that animation work.',
      'scoreZoom', 'bool', true));
    addOption(new Option('FPS Counter',
      'Displays the FPS counter. Disable it to remove the counter update and draw work.',
      'showFPS', 'bool', true));
    addOption(new Option('RAM Usage Display',
      'Displays current RAM usage. Disable it to remove periodic memory-stat updates.',
      'showRamUsage', 'bool', #if mobile false #else true #end));
    addOption(new Option('Peak RAM Display',
      'Displays peak RAM usage. Disable it to remove the additional memory-stat display.',
      'showMaxRamUsage', 'bool', #if mobile false #else true #end));
    addOption(new Option('Botplay Text Fade',
      'Enables fading animations on the Botplay label. Disable to keep the label static.',
      'botTxtFade', 'bool', true));
    addOption(new Option('Combo Popup Stacking',
      'Stacks rating and combo popup objects. Disable if you prefer independent popup placement.',
      'comboStacking', 'bool', true));
    addOption(new Option('Main Menu Tips',
      'Shows rotating tips in the main menu. Disable to remove this extra menu text.',
      'tipTexts', 'bool', #if mobile false #else true #end));
    addOption(new Option('Discord Rich Presence',
      'Enables Discord Rich Presence where the platform supports it. This feature is desktop-only.',
      'discordRPC', 'bool', #if mobile false #else true #end));
    addOption(new Option('Startup Update Check',
      'Checks for updates when the game starts. Disable to avoid the startup network check.',
      'checkForUpdates', 'bool', #if mobile false #else true #end));
    addOption(new Option('Rainbow FPS Counter',
      'Enables the rainbow color effect on the FPS counter. Disable for a static counter.',
      'rainbowFPS', 'bool', false));
    addOption(new Option('No Render-Time GC',
      'Uses the existing render-time garbage-collection preference. This can increase peak RAM; leave off if memory is limited.',
      'noRenderGC', 'bool', false));
    addOption(new Option('GO Taunt Animation',
      'Enables character taunts on the GO countdown event. Disable to skip that optional animation.',
      'tauntOnGo', 'bool', true));
    addOption(new Option('Hide Hitbox Hints',
      'Hides the mobile hitbox hint overlay. Touch controls and gameplay input continue to work.',
      'hideHitboxHints', 'bool', false));
    addOption(new Option('Mobile Button Vibration',
      'Enables short vibration feedback for mobile button presses. Disable to avoid vibration work.',
      'mobileVibration', 'bool', false));
    addOption(new Option('Botplay Watermark',
      'Displays the Botplay watermark. Disable to remove that extra interface element.',
      'botWatermark', 'bool', true));
    addOption(new Option('Old Sustain Note Style',
      'Uses the legacy sustain-note presentation. This is a compatibility/visual option, not a guaranteed FPS boost.',
      'oldSusStyle', 'bool', false));
    addOption(new Option('Render Profiling Overlay',
      'Shows rendered/skipped note counts and frame-phase timings for benchmarking. Keep off during normal play to avoid profiler overhead.',
      'showRendered', 'bool', false));

    final option:Option = new Option('Max Rendered Notes: ', "The max amount of notes that the game can render onscreen.\nTo remove this limit, set it to 0.",
      'maxNotes', 'int', 0);
    addOption(option);

    option.scrollSpeed = 2000;
    option.minValue = 0;
    option.maxValue = 99999;
    option.displayFormat = '%v Notes';

    cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];

    super();
  }
}
