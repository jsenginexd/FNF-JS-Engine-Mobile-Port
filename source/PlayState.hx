package;

import Achievements;
import Character.Boyfriend;
import Conductor.Rating;
import CrossFade;
import DialogueBoxPsych;
import Note;
import Section.SwagSection;
import Shaders;
import Song.SwagSong;
import StageData;
import editors.CharacterEditorState;
import editors.ChartingState;
import flixel.addons.effects.FlxTrail;
import mobile.MotionBlurShader;
import flixel.input.keyboard.FlxKey;
import flixel.ui.FlxBar;
import flixel.util.FlxSort;
import flixel.system.FlxAssets;
import objects.*;
import openfl.events.KeyboardEvent;
import openfl.system.System;
import play.objects.*;
#if SHADERS_ALLOWED
import shaders.ErrorHandledShader;
#end

class PlayState extends MusicBeatState
{
	private var singAnimations:Array<String> = ['singLEFT', 'singDOWN', 'singUP', 'singRIGHT'];

	public static var instance:PlayState;
	public static var STRUM_X = 48;
	public static var STRUM_X_MIDDLESCROLL = -278;

	public var renderPath(default, null):String = ClientPrefs.renderPath;

	public static var middleScroll:Bool = false;

	public static var ratingStuff:Array<Dynamic> = [];

	var lastUpdateTime:Float = 0.0;

	//event variables
	private var isCameraOnForcedPos:Bool = false;

	public var boyfriendMap:Map<String, Boyfriend> = new Map();
	public var dadMap:Map<String, Character> = new Map();
	public var gfMap:Map<String, Character> = new Map();
	public var modchartTweens:Map<String, FlxTween> = new Map<String, FlxTween>();
	public var modchartSprites:Map<String, ModchartSprite> = new Map<String, ModchartSprite>();
	public var modchartTimers:Map<String, FlxTimer> = new Map<String, FlxTimer>();
	public var modchartSounds:Map<String, FlxSound> = new Map<String, FlxSound>();
	public var modchartTexts:Map<String, FlxText> = new Map<String, FlxText>();
	public var modchartSaves:Map<String, FlxSave> = new Map<String, FlxSave>();

	public var hitSoundString:String = ClientPrefs.hitsoundType;

	public var BF_X:Float = 770;
	public var BF_Y:Float = 100;
	public var DAD_X:Float = 100;
	public var DAD_Y:Float = 100;
	public var GF_X:Float = 400;
	public var GF_Y:Float = 130;

	public var songSpeedTween:FlxTween;
	public var songSpeed(default, set):Float = 1;
	public var songSpeedType:String = "multiplicative";

	public var noteKillOffset:Float = 350;

	public var playbackRate(default, set):Float = 1;

	public var npsSpeedMult:Float = 1;
	private var npsWindowCacheValid:Bool = false;
	private var npsWindowCacheSpeed:Float = 0;
	private var npsWindowCacheValue:Float = 0;
	private var botEnergyHudCacheValid:Bool = false;
	private var botEnergyHudCacheValue:Float = 0;
	private var botEnergyHudCacheHeight:Float = 0;

	public var frameCaptured:Int = 0;

	public var boyfriendGroup:FlxSpriteGroup;
	public var dadGroup:FlxSpriteGroup;
	public var gfGroup:FlxSpriteGroup;
	public var grpCrossFade:FlxTypedGroup<CrossFade>;
	public var grpGFCrossFade:FlxTypedGroup<CrossFade>;
	public var grpBFCrossFade:FlxTypedGroup<CrossFade>;
	// One camera-level GLSL pass replaces the old sprite-afterimage trail effect.
	private var motionBlurShader:MotionBlurShader;
	private var motionBlurShaderAttached:Bool = false;
	private var motionBlurLastScrollX:Float = 0.0;
	private var motionBlurLastScrollY:Float = 0.0;
	private var motionBlurHasLastScroll:Bool = false;
	public var shaderUpdates:Array<Float->Void> = [];
	var botplayUsed:Bool = false;
	public static var curStage:String = '';
	public static var stageUI:String = "normal";
	public static var isPixelStage:Bool = false;

	@:noCompletion
	static function get_isPixelStage():Bool
		return stageUI == "pixel" || stageUI.endsWith("-pixel");

	public static var SONG:SwagSong = null;
	public static var isStoryMode:Bool = false;
	public static var wasOriginallyFreeplay:Bool = false;
	public static var storyWeek:Int = 0;
	public static var storyPlaylist:Array<String> = [];
	public static var storyDifficulty:Int = 1;

	var curTime:Float = 0;
	var songCalc:Float = 0;

	public var healthDrainAmount:Float = 0.023;
	public var healthDrainFloor:Float = 0.1;

	var strumsHit:Array<Bool> = [false, false, false, false, false, false, false, false];
	public var splashesPerFrame:Array<Int> = [0, 0, 0, 0];

	public var inst:FlxSound;
	public var vocals:FlxSound;
	public var opponentVocals:FlxSound;
	var intro3:FlxSound;
	var intro2:FlxSound;
	var intro1:FlxSound;
	var introGo:FlxSound;
	public var dad:Character = null;
	public var gf:Character = null;
	public var boyfriend:Boyfriend = null;
	public var bfNoteskin:String = null;
	public var dadNoteskin:String = null;

	public static var iconOffset:Int = 26;

	var tankmanAscend:Bool = false; // funni (2021 nostalgia oh my god)

	public var notes:FlxTypedGroup<Note>;
	public var sustainNotes:FlxTypedGroup<Note>;
	// Compact live lists let mobile note updates skip dead pooled sprites; Flixel groups remain for compatibility and drawing.
	private var activeChartNotes:Array<Note> = [];
	private var activeSustainChartNotes:Array<Note> = [];
	#if mobile
	// Cursor for incremental static-sprite frame preparation during level entry.
	private var mobileLevelWarmupIndex:Int = 0;
	#end
	// Stable tombstones keep live-note iteration order unchanged after removals.
	private var activeChartTombstones:Int = 0;
	private var activeSustainChartTombstones:Int = 0;
	public var killNotes:Array<Note> = [];
	// O(1) free lists replace FlxTypedGroup.recycle(), which linearly scans
	// every member and becomes quadratic during dense chart spawn bursts.
	private var freeNotes:Array<Note> = [];
	private var freeSustainNotes:Array<Note> = [];
	public var unspawnNotes:Array<PreloadedChartNote> = [];
	public var eventNotes:Array<EventNote> = [];

	//Handles the new epic mega sexy cam code that i've done
	public var camFollow:FlxPoint;
	public var camFollowPos:FlxObject;
	private static var prevCamFollow:FlxPoint;
	private static var prevCamFollowPos:FlxObject;

	public var strumLineNotes:FlxTypedGroup<StrumNote>;
	public var opponentStrums:FlxTypedGroup<StrumNote>;
	public var playerStrums:FlxTypedGroup<StrumNote>;
	public var grpHoldSplashes:FlxTypedGroup<SustainSplash>;
	public var grpNoteSplashes:FlxTypedGroup<NoteSplash>;

	public var camZooming:Bool = false;
	public var camZoomingMult:Float = 1;
	public var camZoomingDecay:Float = 2.5;
	private var curSong:String = "";

	public var gfSpeed:Int = 1;
	public var health:Float;
	private var displayedHealth:Float;
	public var maxHealth:Float = 2;

	public var botEnergy:Float = 1;

	public var totalNotesPlayed:Float = 0;
	public var combo:Float = 0;
	public var maxCombo:Float = 0;
	public var missCombo:Int = 0;

	var notesAddedCount:Int = 0;
	var eventIndex:Int = 0;

	var endingTimeLimit:Int = 20;

	//current zoom factor for camGame. Affects how much camGame is zoomed by, so tweening can actually be used.
	var camBopFactor:Float = 0;
	var camBopInterval:Float = 4;
	var camBopIntensity:Float = 1;

	var twistShit:Float = 1;
	var twistAmount:Float = 1;
	var camTwistIntensity:Float = 0;
	var camTwistIntensity2:Float = 3;
	var camTwist:Bool = false;

	private var healthBarBG:AttachedSprite; //The image used for the health bar.
	public var healthBar:FlxBar;
	var songPercent:Float = 0;

	private var timeBarBG:AttachedSprite;
	public var timeBar:FlxBar;

	private var energyBarBG:AttachedSprite;
	public var energyBar:FlxBar;
	public var energyTxt:FlxText;

	public var ratingsData:Array<Rating> = Rating.loadDefault();
	public var perfects:Int = 0;
	public var sicks:Int = 0;
	public var goods:Int = 0;
	public var bads:Int = 0;
	public var shits:Int = 0;
	public var nps:Float = 0;
	public var maxNPS:Float = 0;
	public var oppNPS:Float = 0;
	public var maxOppNPS:Float = 0;
	public var enemyHits:Float = 0;
	public var opponentNoteTotal:Float = 0;
	public var polyphonyOppo:Float = 1;
	public var polyphonyBF:Float = 1;

	var pixelShitPart1:String = "";
	var pixelShitPart2:String = '';

	private var lerpingScore:Bool = false;

	private var generatedMusic:Bool = false;
	public var endingSong:Bool = false;
	public var startingSong:Bool = false;
	private var updateTime:Bool = true;
	public static var changedDifficulty:Bool = false;
	public static var chartingMode:Bool = false;
	public static var playerIsCheating:Bool = false; //Whether the player is cheating. Enables if you change BOTPLAY or Practice Mode in the Pause menu

	public static var disableBotWatermark:Bool = false;

	public var shownScore:Float = 0;

	public var fcStrings:Array<String> = ['No Play', 'PFC', 'SFC', 'GFC', 'BFC', 'FC', 'SDCB', 'Clear', 'TDCB', 'QDCB'];
	public var hitStrings:Array<String> = ['Perfect!!!', 'Sick!!', 'Good!', 'Bad.', 'Shit.', 'Miss..'];

	var charChangeTimes:Array<Float> = [];
	var charChangeNames:Array<String> = [];
	var charChangeTypes:Array<Int> = [];
	// Cursors avoid Array.shift(), which moves all remaining entries per event.
	var charChangeIndex:Int = 0;

	var multiChangeEvents:Array<Array<Float>> = [[], []];
	var multiChangeIndex:Int = 0;

	//Gameplay settings
	public var healthGain:Float = 1;
	public var healthLoss:Float = 1;
	public var hpDrainLevel:Float = 1;
	public var instakillOnMiss:Bool = false;
	public var sickOnly:Bool = false;
	public var cpuControlled(default, set):Bool = false;
	inline function set_cpuControlled(value:Bool){
		cpuControlled = value;
		if (botplayTxt != null) // this assures it'll always show up
			botplayTxt.visible = (!ClientPrefs.hideHud && ClientPrefs.botTxtStyle != 'Hide') ? cpuControlled : false;

		return cpuControlled;
	}
	public var practiceMode:Bool = false;
	public var opponentDrain:Bool = false;
	public static var opponentChart:Bool = false;
	public static var bothSides:Bool = false;
	var randomMode:Bool = false;
	var flip:Bool = false;
	var stairs:Bool = false;
	var waves:Bool = false;
	var oneK:Bool = false;
	var randomSpeedThing:Bool = false;
	public var trollingMode:Bool = false;
	public var jackingtime:Float = 0;
	public var minSpeed:Float = 0.1;
	public var maxSpeed:Float = 10;

	public var botplaySine:Float = 0;
	public var botplayTxt:FlxText;
	public var renderedTxt:FlxText;

	public var iconP1:HealthIcon;
	public var iconP2:HealthIcon;
	public var camHUD:FlxCamera;
	public var camGame:FlxCamera;
	public var camOther:FlxCamera;
	public var cameraSpeed:Float = 1;
	var hitsoundImage:FlxSprite;
	var hitsoundImageToLoad:String;
	var hitsoundImageChecked:Bool = false;
	var hitsoundImageShared:Bool = false;
	var hitsoundImageMod:Bool = false;

	//ok moxie this doesn't cause memory leaks
	public var scoreTxtUpdateFrame:Int = 0;
	public var popUpsFrame:Int = 0;
	public var missRecalcsPerFrame:Int = 0;
	public var hitImagesFrame:Int = 0;

	var npsSum:Float = 0; // running totals of the two NPS arrays (no need to re-add every hit each frame)
	var oppNpsSum:Float = 0;
	var notesHitArray:Array<Float> = [];
	var oppNotesHitArray:Array<Float> = [];
	var notesHitDateArray:Array<Float> = [];
	var oppNotesHitDateArray:Array<Float> = [];
	// NPS history uses read cursors instead of shifting every remaining item
	// from the front of four arrays whenever a time window expires.
	var notesHitStartIndex:Int = 0;
	var oppNotesHitStartIndex:Int = 0;

	var dialogue:Array<String> = ['blah blah blah', 'coolswag'];
	var dialogueJson:DialogueFile = null;

	var EngineWatermark:FlxText;

	public static var screenshader:Shaders.PulseEffectAlt;

	var disableTheTripper:Bool = false;
	var disableTheTripperAt:Int;

	var heyTimer:Float;

	public var singDurMult:Int = 1;

	//ms timing popup shit
	public var msTxt:MSText;
	public var msTimer:FlxTimer = null;
	public var restartTimer:FlxTimer = null;

	//ms timing popup shit except for simplified ratings
	public var judgeTxt:JudgeText;
	public var judgeTxtTimer:FlxTimer = null;

	public var oppScore:Float = 0;
	public var songScore:Float = 0;
	public var songHits:Int = 0;
	public var songMisses:Float = 0;
	public var scoreTxt:FlxText;
	var timeTxt:FlxText;

	var scoreTxtTween:FlxTween;

	public static var campaignScore:Float = 0;
	public static var campaignMisses:Int = 0;
	public static var seenCutscene:Bool = false;
	public static var deathCounter:Int = 0;

	public static var shouldDrainHealth:Bool = false;

	//Private value for defaultCamZoom. This is so tweening can be used without calling a 'set' function every frame.
	private var _defaultCamZoom:Float = 1.05;

	public var defaultCamZoom(get, set):Float;

	public var ogCamZoom:Float = 1.05;

	// how big to stretch the pixel art assets
	public static var daPixelZoom:Float = 6;

	public static var sectionsLoaded:Int = 0;
	public var notesLoadedRN:Int = 0;

	public var inCutscene:Bool = false;
	public var skipCountdown:Bool = false;
	var songLength:Float = 0;

	public var boyfriendCameraOffset:Array<Float> = null;
	public var opponentCameraOffset:Array<Float> = null;
	public var girlfriendCameraOffset:Array<Float> = null;

	var heyStopTrying:Bool = false;

	#if desktop
	// Discord RPC variables
	var storyDifficultyText:String = "";
	var detailsText:String = "";
	var detailsPausedText:String = "";
	#end

	//Achievement shit
	var keysPressed:Array<Bool> = [];
	var boyfriendIdleTime:Float = 0.0;
	var boyfriendIdled:Bool = false;

	// Lua shit
	#if LUA_ALLOWED
	public var luaArray:Array<FunkinLua> = [];
	private var luaDebugGroup:FlxTypedGroup<DebugLuaText>;
	#end
	public var introSoundsSuffix:String = '';

	// Debug buttons
	private var debugKeysChart:Array<FlxKey>;
	private var debugKeysCharacter:Array<FlxKey>;

	// Less laggy controls
	private var keysArray:Array<Dynamic>;
	private var controlArray:Array<String>;

	public var songName:String;

	var formattedScore:String;
	var formattedSongMisses:String;
	var formattedCombo:String;
	var formattedMaxCombo:String;
	var formattedNPS:String;
	var formattedMaxNPS:String;
	var formattedOppNPS:String;
	var formattedMaxOppNPS:String;
	var npsString:String;
	var accuracy:String;
	var fcString:String;
	var hitsound:FlxSound;

	var botText:String;
	var tempScore:String;

	var startingTime:Float = haxe.Timer.stamp();
	var endingTime:Float = haxe.Timer.stamp();

	// FFMpeg values :)
	var ffmpegMode = ClientPrefs.ffmpegMode;
	var targetFPS = ClientPrefs.targetFPS;
	var unlockFPS = ClientPrefs.unlockFPS;
	var renderGCRate = ClientPrefs.renderGCRate;
	static var capture:Screenshot = new Screenshot();

	// Callbacks for stages
	public var startCallback:Void->Void = null;
	public var endCallback:Void->Void = null;

	override public function create()
	{
		#if mobile
		mobileHitbox = true; // gameplay uses the hitbox lanes instead of the menu pad
		#end
		FlxG.mouse.visible = false;
		//Stops playing on a height that isn't divisible by 2
		if (ClientPrefs.ffmpegMode && ClientPrefs.resolution != null) {
			#if desktop
			var resolutionValue = cast(ClientPrefs.resolution, String);

			if (resolutionValue != null) {
				var parts = resolutionValue.split('x');

				if (parts.length == 2) {
					var width = Std.parseInt(parts[0]);
					var height = Std.parseInt(parts[1]);

					if (width != null && height != null) {
						CoolUtil.resetResScale(width, height);
						FlxG.resizeGame(width, height);
						lime.app.Application.current.window.width = width;
						lime.app.Application.current.window.height = height;
					}
				}
			}
			#end
		}
		if (ffmpegMode) {
			if (unlockFPS)
			{
				FlxG.updateFramerate = 1000;
				FlxG.drawFramerate = 1000;
			}
			FlxG.fixedTimestep = true;
			FlxG.animationTimeScale = ClientPrefs.framerate / targetFPS;
			if (!ClientPrefs.oldFFmpegMode) initRender(renderPath);
			FlxG.signals.preStateSwitch.addOnce(() -> stopRender());
		}

		if (noteLimit == 0) noteLimit = 2147483647;

		if (FileSystem.exists(Paths.getSharedPath('sounds/hitsounds/' + ClientPrefs.hitsoundType.toLowerCase() + '.txt')))
			hitsoundImageToLoad = File.getContent(Paths.getSharedPath('sounds/hitsounds/' + ClientPrefs.hitsoundType.toLowerCase() + '.txt'));
		else if (FileSystem.exists(Paths.modFolders('sounds/hitsounds/' + ClientPrefs.hitsoundType.toLowerCase() + '.txt')))
			hitsoundImageToLoad = File.getContent(Paths.modFolders('sounds/hitsounds/' + ClientPrefs.hitsoundType.toLowerCase() + '.txt'));

		inline cpp.vm.Gc.enable(ClientPrefs.enableGC || ffmpegMode && !ClientPrefs.noRenderGC); //lagspike prevention
		#if mobile
		// The cache dump already releases unused GPU graphics. Avoid forcing a
		// major GC + heap compaction before every song; it stalls level entry.
		Paths.clearStoredMemory(false, false);
		#else
		inline Paths.clearStoredMemory();
		#if sys
		System.gc();
		#end
		#end

		// for lua
		instance = this;

		screenshader = new PulseEffectAlt();

		debugKeysChart = ClientPrefs.copyKey(ClientPrefs.keyBinds.get('debug_1'));
		debugKeysCharacter = ClientPrefs.copyKey(ClientPrefs.keyBinds.get('debug_2'));
		PauseSubState.songName = null; //Reset to default
		playbackRate = ClientPrefs.getGameplaySetting('songspeed', 1);

		keysArray = [];

		controlArray = ['NOTE_LEFT', 'NOTE_DOWN', 'NOTE_UP', 'NOTE_RIGHT'];

		for (e in controlArray)
			keysArray.push(ClientPrefs.copyKey(ClientPrefs.keyBinds.get(e.toLowerCase())));

		// For the "Just the Two of Us" achievement
		for (i in 0...keysArray.length)
		{
			keysPressed.push(false);
		}

		screenshader.waveAmplitude = 1;
		screenshader.waveFrequency = 2;
		screenshader.waveSpeed = 1;
		screenshader.shader.time = new flixel.math.FlxRandom().float(-100000, 100000);

		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();

		// Gameplay settings
		healthGain = ClientPrefs.getGameplaySetting('healthgain', 1);
		healthLoss = ClientPrefs.getGameplaySetting('healthloss', 1);
		hpDrainLevel = ClientPrefs.getGameplaySetting('drainlevel', 1);
		instakillOnMiss = ClientPrefs.getGameplaySetting('instakill', false);
		sickOnly = ClientPrefs.getGameplaySetting('onlySicks', false);
		practiceMode = ClientPrefs.getGameplaySetting('practice', false);
		cpuControlled = ClientPrefs.getGameplaySetting('botplay', false);
		opponentChart = ClientPrefs.getGameplaySetting('opponentplay', false);
		bothSides = ClientPrefs.getGameplaySetting('bothsides', false);
		trollingMode = ClientPrefs.getGameplaySetting('thetrollingever', false);
		opponentDrain = ClientPrefs.getGameplaySetting('opponentdrain', false);
		randomMode = ClientPrefs.getGameplaySetting('randommode', false);
		flip = ClientPrefs.getGameplaySetting('flip', false);
		stairs = ClientPrefs.getGameplaySetting('stairmode', false);
		waves = ClientPrefs.getGameplaySetting('wavemode', false);
		oneK = ClientPrefs.getGameplaySetting('onekey', false);
		randomSpeedThing = ClientPrefs.getGameplaySetting('randomspeed', false);
		jackingtime = ClientPrefs.getGameplaySetting('jacks', 0);
		minSpeed = ClientPrefs.getGameplaySetting('randomspeedmin', 0.1);
		maxSpeed = ClientPrefs.getGameplaySetting('randomspeedmax', 10);

		middleScroll = ClientPrefs.middleScroll || bothSides;
		if (bothSides) opponentChart = false;

		if (ffmpegMode)
			cpuControlled = true;

		camGame = new FlxCamera();
		camHUD = new FlxCamera();
		camOther = new FlxCamera();
		camHUD.bgColor.alpha = camOther.bgColor.alpha = 0;

		FlxG.cameras.reset(camGame);
		#if mobile mobile.FullScreenScaleMode.extend(camGame); #end
		FlxG.cameras.add(camHUD, false);
		FlxG.cameras.add(camOther, false);
		grpHoldSplashes = new FlxTypedGroup<SustainSplash>((ClientPrefs.maxSplashLimit != 0 ? ClientPrefs.maxSplashLimit : 10000));
		grpNoteSplashes = new FlxTypedGroup<NoteSplash>((ClientPrefs.maxSplashLimit != 0 ? ClientPrefs.maxSplashLimit : 10000));

		FlxG.cameras.setDefaultDrawTarget(camGame, true);

		persistentUpdate = true;
		persistentDraw = true;
		if (SONG == null)
			SONG = Song.loadFromJson('test');

		Conductor.mapBPMChanges(SONG);
		Conductor.changeBPM(SONG.bpm);

		if (!chartingMode) CoolUtil.currentDifficulty = CoolUtil.difficultyString();

		#if desktop
		storyDifficultyText = CoolUtil.difficulties[storyDifficulty];

		// String that contains the mode defined here so it isn't necessary to call changePresence for each mode
		if (isStoryMode)
			detailsText = "Story Mode: " + WeekData.getCurrentWeek().weekName;
		else
			detailsText = "Freeplay";

		// String for when the game is paused
		detailsPausedText = "BRB! - " + detailsText;
		#end

		GameOverSubstate.resetVariables();
		songName = Paths.formatToSongPath(SONG.song);
		curStage = (!ClientPrefs.charsAndBG ? "" : SONG.stage);
		//trace('stage is: ' + curStage);
		if(SONG.stage == null || SONG.stage.length < 1)
			curStage = StageData.vanillaSongStage(Song.loadedSongName);

		SONG.stage = curStage;

		var stageData:StageFile = StageData.getStageFile(curStage);

		stageUI = "normal";
		if (stageData.stageUI != null && stageData.stageUI.trim().length > 0)
			stageUI = stageData.stageUI;
		else if (stageData.isPixelStage)
			stageUI = "pixel";

		_defaultCamZoom = ogCamZoom = stageData.defaultZoom;
		isPixelStage = stageData.isPixelStage;
		BF_X = stageData.boyfriend[0];
		BF_Y = stageData.boyfriend[1];
		GF_X = stageData.girlfriend[0];
		GF_Y = stageData.girlfriend[1];
		DAD_X = stageData.opponent[0];
		DAD_Y = stageData.opponent[1];

		if(stageData.camera_speed != null)
			cameraSpeed = stageData.camera_speed;

		boyfriendCameraOffset = stageData.camera_boyfriend;
		if(boyfriendCameraOffset == null) //Fucks sake should have done it since the start :rolling_eyes:
			boyfriendCameraOffset = [0, 0];

		opponentCameraOffset = stageData.camera_opponent;
		if(opponentCameraOffset == null)
			opponentCameraOffset = [0, 0];

		girlfriendCameraOffset = stageData.camera_girlfriend;
		if(girlfriendCameraOffset == null)
			girlfriendCameraOffset = [0, 0];

		boyfriendGroup = new FlxSpriteGroup(BF_X, BF_Y);
		dadGroup = new FlxSpriteGroup(DAD_X, DAD_Y);
		gfGroup = new FlxSpriteGroup(GF_X, GF_Y);

		startCallback = startCountdown;
		endCallback = endSong;

		switch (curStage)
		{
			case 'stage': new stages.StageWeek1(); //Week 1
			case 'spooky': new stages.Spooky(); //Week 2
			case 'philly': new stages.Philly(); //Week 3
			case 'limo': new stages.Limo(); //Week 4
			case 'mall': new stages.Mall(); //Week 5 - Cocoa, Eggnog
			case 'mallEvil': new stages.MallEvil(); //Week 5 - Winter Horrorland
			case 'school': new stages.School(); //Week 6 - Senpai, Roses
			case 'schoolEvil': new stages.SchoolEvil(); //Week 6 - Thorns
			case 'tank': new stages.Tank(); //Week 7 - Ugh, Guns, Stress
			case 'phillyStreets': new stages.PhillyStreets(); 	//Weekend 1 - Darnell, Lit Up, 2Hot
			case 'phillyBlazin': new stages.PhillyBlazin();	//Weekend 1 - Blazin
			case 'phillyStreetsBF': new stages.PhillyStreetsBF(); //Darnell (BF Mix)
		}

		if (Paths.formatToSongPath(SONG.song) == 'stress')
			GameOverSubstate.characterName = 'bf-holding-gf-dead';

		if (Note.globalRgbShaders.length > 0) Note.globalRgbShaders = [];
		Paths.initDefaultSkin(SONG.arrowSkin);
		if (!mobile.MobileOptimization.usePixelNoteSkin(isPixelStage))
			Paths.initNote(Paths.defaultSkin);

		if(isPixelStage) {
			introSoundsSuffix = '-pixel';
		}

		if (ClientPrefs.crossFadeLimit != null)
			grpCrossFade = new FlxTypedGroup<CrossFade>(ClientPrefs.crossFadeLimit); // limit
		else
			grpCrossFade = new FlxTypedGroup<CrossFade>(4); // limit

		if (ClientPrefs.crossFadeLimit != null)
			grpGFCrossFade = new FlxTypedGroup<CrossFade>(ClientPrefs.crossFadeLimit); // limit
		else
			grpGFCrossFade = new FlxTypedGroup<CrossFade>(4); // limit

		if (ClientPrefs.boyfriendCrossFadeLimit != null)
			grpBFCrossFade = new FlxTypedGroup<CrossFade>(ClientPrefs.boyfriendCrossFadeLimit); // limit
		else
			grpBFCrossFade = new FlxTypedGroup<CrossFade>(1); // limit

		// These groups are updated manually in PlayState.update so their
		// empty member arrays are not traversed by the normal state update.
		grpCrossFade.active = false;
		grpGFCrossFade.active = false;
		grpBFCrossFade.active = false;
		add(grpCrossFade);
		add(grpGFCrossFade);
		add(grpBFCrossFade);

		add(gfGroup); //Needed for blammed lights

		add(dadGroup);
		add(boyfriendGroup);

		#if LUA_ALLOWED
		luaDebugGroup = new FlxTypedGroup<DebugLuaText>();
		luaDebugGroup.cameras = [camOther];
		add(luaDebugGroup);
		#end

		// "GLOBAL" SCRIPTS
		#if LUA_ALLOWED
		var filesPushed:Array<String> = [];
		var foldersToCheck:Array<String> = [Paths.getPreloadPath('scripts/')];

		#if MODS_ALLOWED
		foldersToCheck.insert(0, Paths.mods('scripts/'));
		if(Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
			foldersToCheck.insert(0, Paths.mods(Mods.currentModDirectory + '/scripts/'));

		for(mod in Mods.getGlobalMods())
			foldersToCheck.insert(0, Paths.mods(mod + '/scripts/'));
		#end

		for (folder in foldersToCheck)
		{
			if(FileSystem.exists(folder))
			{
				for (file in FileSystem.readDirectory(folder))
				{
					if(file.endsWith('.lua') && !filesPushed.contains(file))
					{
						new FunkinLua(folder + file);
						filesPushed.push(file);
					}
				}
			}
		}
		#end

		// STAGE SCRIPTS
		#if (MODS_ALLOWED && LUA_ALLOWED)
		startLuasOnFolder('stages/' + curStage + '.lua');
		#end
		var gfVersion:String = SONG.gfVersion;

		if(gfVersion == null || gfVersion.length < 1)
		{
			switch (curStage)
			{
				case 'limo':
					gfVersion = 'gf-car';
				case 'mall' | 'mallEvil':
					gfVersion = 'gf-christmas';
				case 'school' | 'schoolEvil':
					gfVersion = 'gf-pixel';
				case 'tank':
					gfVersion = 'gf-tankmen';
				default:
					gfVersion = 'gf';
			}


			switch(Paths.formatToSongPath(SONG.song))
			{
				case 'stress':
					gfVersion = 'pico-speaker';
			}
			SONG.gfVersion = gfVersion; //Fix for the Chart Editor
		}
		health = maxHealth / 2;
		displayedHealth = maxHealth / 2;

		if (!stageData.hide_girlfriend && ClientPrefs.charsAndBG)
		{
			gf = new Character(0, 0, gfVersion);
			startCharacterPos(gf);
			gfGroup.scrollFactor.set(0.95, 0.95);
			gfGroup.add(gf);
			startCharacterLua(gf.curCharacter);
		}

		var ratingQuoteStuff:Array<Dynamic> = Mods.mergeAllTextsNamed('data/ratingQuotes/${ClientPrefs.rateNameStuff}.txt', '', true);
		if (ratingQuoteStuff == null || ratingQuoteStuff.indexOf(null) != -1){
			trace('Failed to find quotes for ratings!');
			// this should help fix a crash
			ratingQuoteStuff = [
				['How are you this bad?', 0.1],
				['You Suck!', 0.2],
				['Horribly Shit', 0.3],
				['Shit', 0.4],
				['Bad', 0.5],
				['Bruh', 0.6],
				['Meh', 0.69],
				['Nice', 0.7],
				['Good', 0.8],
				['Great', 0.9],
				['Sick!', 1],
				['Perfect!!', 1]
			];
			ratingStuff = ratingQuoteStuff.copy();
		}
		else
		{
			for (i in 0...ratingQuoteStuff.length)
			{
				var quotes:Array<Dynamic> = ratingQuoteStuff[i].split(',');
				if (quotes.length > 2) //In case your quote has more than 1 comma
				{
					var quotesToRemove:Int = 0;
					for (i in 1...quotes.length-1)
					{
						quotesToRemove++;
						quotes[0] += ',' + quotes[i];
					}
					if (quotesToRemove > 0)
						quotes.splice(1, quotesToRemove);

				}
				ratingStuff.push(quotes);
			}
		}

		if (!ClientPrefs.charsAndBG)
		{
			dad = new Character(0, 0, "");
			dadGroup.add(dad);

			boyfriend = new Boyfriend(0, 0, "");
			boyfriendGroup.add(boyfriend);
		} else {
			dad = new Character(0, 0, SONG.player2);
			startCharacterPos(dad, true);
			dadGroup.add(dad);
			startCharacterLua(dad.curCharacter);
			dadNoteskin = dad.noteskin;

			boyfriend = new Boyfriend(0, 0, SONG.player1);
			startCharacterPos(boyfriend);
			boyfriendGroup.add(boyfriend);
			startCharacterLua(boyfriend.curCharacter);
			bfNoteskin = boyfriend.noteskin;
		}

		shouldDrainHealth = (opponentDrain || (opponentChart ? boyfriend.healthDrain : dad.healthDrain));
		if (!opponentDrain && !Math.isNaN((opponentChart ? boyfriend : dad).drainAmount) && (opponentChart ? boyfriend : dad).drainFloor != 0) healthDrainAmount = opponentChart ? boyfriend.drainAmount : dad.drainAmount;
		if (!opponentDrain && !Math.isNaN((opponentChart ? boyfriend : dad).drainFloor) && (opponentChart ? boyfriend : dad).drainFloor != 0) healthDrainFloor = opponentChart ? boyfriend.drainFloor : dad.drainFloor;

		var camPos:FlxPoint = FlxPoint.get(girlfriendCameraOffset[0], girlfriendCameraOffset[1]);
		if(gf != null)
		{
			camPos.x += gf.getGraphicMidpoint().x + gf.cameraPosition[0];
			camPos.y += gf.getGraphicMidpoint().y + gf.cameraPosition[1];
		}

		if(dad.curCharacter.startsWith('gf')) {
			dad.setPosition(GF_X, GF_Y);
			if(gf != null)
				gf.visible = false;
		}

		var file:String = Paths.json(songName + '/dialogue'); //Checks for json/Psych Engine dialogue
		if (OpenFlAssets.exists(file)) {
			dialogueJson = DialogueBoxPsych.parseDialogue(file);
		}

		var file:String = Paths.txt(songName + '/' + songName + 'Dialogue'); //Checks for vanilla/Senpai dialogue
		if (OpenFlAssets.exists(file)) {
			dialogue = CoolUtil.coolTextFile(file);
		}

		Conductor.songPosition = -5000 / Conductor.songPosition;

		popUpGroup = new FlxTypedSpriteGroup<Popup>();
		add(popUpGroup);

		var showTime:Bool = (ClientPrefs.timeBarType != 'Disabled');

		timeTxt = new FlxText(STRUM_X + (FlxG.width / 2) - 248, 19, 400, "", 32);
		timeTxt.scrollFactor.set();
		timeTxt.alpha = 0;
		timeTxt.borderSize = 2;
		timeTxt.visible = showTime;
		if(ClientPrefs.downScroll) timeTxt.y = FlxG.height - 44;
		switch (ClientPrefs.timeBarStyle)
		{
			case 'Vanilla':
				timeTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
				timeTxt.borderSize = 2;

			case 'Leather Engine':
				timeTxt.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
				timeTxt.borderSize = 2;

			case 'JS Engine':
				timeTxt.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
				timeTxt.borderSize = 3;

			case 'TGT V4':
				timeTxt.setFormat(Paths.font("calibri.ttf"), 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
				timeTxt.borderSize = 2;

			case 'Kade Engine':
				timeTxt.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
				timeTxt.borderSize = 1;

			case 'Dave Engine':
				timeTxt.setFormat(Paths.font("comic.ttf"), 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
				timeTxt.borderSize = 2;

			case 'Doki Doki+':
				timeTxt.setFormat(Paths.font("Aller_rg.ttf"), 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
				timeTxt.borderSize = 2;

			case 'VS Impostor':
				timeTxt.x = STRUM_X + (FlxG.width / 2) - 585;
				timeTxt.setFormat(Paths.font("vcr.ttf"), 14, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
				timeTxt.borderSize = 1;
		}


		if(ClientPrefs.timeBarType == 'Song Name')
		{
			timeTxt.text = SONG.song;
		}
		updateTime = showTime;

		timeBarBG = new AttachedSprite('timeBar');
		timeBarBG.x = timeTxt.x;
		timeBarBG.y = timeTxt.y + (timeTxt.height / 4);  // Adjust y position if needed for specific timeBarTypes
		timeBarBG.scrollFactor.set();
		timeBarBG.alpha = 0;
		timeBarBG.visible = showTime && !ClientPrefs.timeBarType.contains('(No Bar)');
		timeBarBG.xAdd = -4;
		timeBarBG.yAdd = -4;
		add(timeBarBG);

		timeBar = new FlxBar(timeBarBG.x + 4, timeBarBG.y + 4, LEFT_TO_RIGHT, Std.int(timeBarBG.width - 8), Std.int(timeBarBG.height - 8), this,
			'songPercent', 0, 1);
		timeBar.scrollFactor.set();
		timeBar.numDivisions = 800; // Adjust numDivisions if needed for performance
		timeBar.alpha = 0;
		timeBar.visible = showTime && !ClientPrefs.timeBarType.contains('(No Bar)');
		if (ClientPrefs.timeBarStyle != 'Dave Engine') add(timeBar);
		timeBarBG.sprTracker = timeBar;

		switch (ClientPrefs.timeBarStyle) {
			case 'VS Impostor':
				timeBarBG.loadGraphic(Paths.image('impostorTimeBar'));
				timeBar.createFilledBar(0xFF2e412e, 0xFF44d844);
				timeTxt.x += 10;
				timeTxt.y += 4;

			case 'Vanilla', 'TGT V4':
				timeBarBG.loadGraphic(Paths.image('timeBar'));
				timeBar.createFilledBar(FlxColor.BLACK, FlxColor.WHITE);
				timeBarBG.color = FlxColor.BLACK;

			case 'Leather Engine':
				if (timeBarBG != null && timeBar != null){
					timeBarBG.destroy();
					timeBar.destroy();
				}
				timeBarBG = new AttachedSprite('editorHealthBar');
				timeBarBG.x = timeTxt.x;
				timeBarBG.y = timeTxt.y + (timeTxt.height / 8);
				timeBarBG.scrollFactor.set();
				timeBarBG.alpha = 0;
				timeBarBG.visible = showTime && !ClientPrefs.timeBarType.contains('(No Bar)');
				timeBarBG.color = FlxColor.BLACK;
				timeBarBG.xAdd = -4;
				timeBarBG.yAdd = -4;
				timeBarBG.screenCenter(X);
				add(timeBarBG);

				timeBar = new FlxBar(timeBarBG.x + 4, timeBarBG.y + 4, LEFT_TO_RIGHT, Std.int(timeBarBG.width - 8), Std.int(timeBarBG.height - 8), this,
				'songPercent', 0, 1);
				timeBar.scrollFactor.set();
				timeBar.createFilledBar(FlxColor.BLACK, FlxColor.WHITE);
				timeBar.numDivisions = 400; //How much lag this causes?? Should i tone it down to idk, 400 or 200?
				timeBar.alpha = 0;
				timeBar.visible = showTime && !ClientPrefs.timeBarType.contains('(No Bar)');
				add(timeBar);
				timeBarBG.sprTracker = timeBar;

			case 'Kade Engine':
				if (timeBarBG != null && timeBar != null){
					timeBarBG.destroy();
					timeBar.destroy();
				}
				timeBarBG = new AttachedSprite('editorHealthBar');
				timeBarBG.x = timeTxt.x;
				timeBarBG.y = timeTxt.y + (timeTxt.height / 8);
				timeBarBG.scrollFactor.set();
				timeBarBG.alpha = 0;
				timeBarBG.visible = showTime && !ClientPrefs.timeBarType.contains('(No Bar)');
				timeBarBG.color = FlxColor.BLACK;
				timeBarBG.xAdd = -4;
				timeBarBG.yAdd = -4;
				timeBarBG.screenCenter(X);
				add(timeBarBG);

				timeBar = new FlxBar(timeBarBG.x + 4, timeBarBG.y + 4, LEFT_TO_RIGHT, Std.int(timeBarBG.width - 8), Std.int(timeBarBG.height - 8), this,
				'songPercent', 0, 1);
				timeBar.scrollFactor.set();
				timeBar.createFilledBar(FlxColor.GRAY, FlxColor.LIME);
				timeBar.numDivisions = 800; //How much lag this causes?? Should i tone it down to idk, 400 or 200?
				timeBar.alpha = 0;
				timeBar.visible = showTime && !ClientPrefs.timeBarType.contains('(No Bar)');
				add(timeBar);
				timeBarBG.sprTracker = timeBar;

			case 'Dave Engine':
				if (timeBarBG != null && timeBar != null){
					timeBarBG.destroy();
					timeBar.destroy();
				}
				timeBarBG = new AttachedSprite('DnBTimeBar');
				timeBarBG.screenCenter(X);
				timeBarBG.y = timeTxt.y + (timeTxt.height / 4);
				timeBarBG.antialiasing = true;
				timeBarBG.scrollFactor.set();
				timeBarBG.visible = showTime && !ClientPrefs.timeBarType.contains('(No Bar)');
				timeBarBG.xAdd = -4;
				timeBarBG.yAdd = -4;
				add(timeBarBG);

				timeBar = new FlxBar(timeBarBG.x + 4, timeBarBG.y + 4, LEFT_TO_RIGHT, Std.int(timeBarBG.width - 8), Std.int(timeBarBG.height - 8), this,
				'songPercent', 0, 1);
				timeBar.scrollFactor.set();
				timeBar.numDivisions = 800; //How much lag this causes?? Should i tone it down to idk, 400 or 200?
				timeBar.alpha = 0;
				timeBar.visible = showTime && !ClientPrefs.timeBarType.contains('(No Bar)');
				timeBarBG.sprTracker = timeBar;
				timeBar.createFilledBar(FlxColor.GRAY, FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]));
				insert(members.indexOf(timeBarBG), timeBar);

			case 'Doki Doki+':
				timeBarBG.loadGraphic(Paths.image("dokiTimeBar"));
				timeBarBG.screenCenter(X);
				timeBar.createGradientBar([FlxColor.TRANSPARENT], [FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]), FlxColor.fromRGB(boyfriend.healthColorArray[0], boyfriend.healthColorArray[1], boyfriend.healthColorArray[2])]);

			case 'JS Engine':
				if (timeBarBG != null && timeBar != null){
					timeBarBG.destroy();
					timeBar.destroy();
				}
				timeBarBG = new AttachedSprite('healthBar');
				timeBarBG.screenCenter(X);
				timeBarBG.x = timeTxt.x;
				timeBarBG.y = timeTxt.y + (timeTxt.height / 8);
				timeBarBG.scrollFactor.set();
				timeBarBG.alpha = 0;
				timeBarBG.visible = showTime && !ClientPrefs.timeBarType.contains('(No Bar)');
				timeBarBG.color = FlxColor.BLACK;
				timeBarBG.xAdd = -4;
				timeBarBG.yAdd = -4;
				timeBarBG.screenCenter(X);
				add(timeBarBG);

				timeBar = new FlxBar(timeBarBG.x + 4, timeBarBG.y + 4, LEFT_TO_RIGHT, Std.int(timeBarBG.width - 8), Std.int(timeBarBG.height - 8), this,
				'songPercent', 0, 1);
				timeBar.scrollFactor.set();
				timeBar.numDivisions = 1000; //How much lag this causes?? Should i tone it down to idk, 400 or 200?
				timeBar.alpha = 0;
				timeBar.visible = showTime && !ClientPrefs.timeBarType.contains('(No Bar)');
				timeBarBG.sprTracker = timeBar;
				timeBar.createGradientBar([FlxColor.TRANSPARENT], [FlxColor.fromRGB(boyfriend.healthColorArray[0], boyfriend.healthColorArray[1], boyfriend.healthColorArray[2]), FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2])]);
			add(timeBar);
		}
		add(timeTxt);

		timeBarBG.visible = showTime && !ClientPrefs.timeBarType.contains('(No Bar)');

		energyBarBG = new AttachedSprite('timeBar');
		energyBarBG.x = FlxG.width * 0.81;
		energyBarBG.y = FlxG.height / 2;  // Adjust y position if needed for specific timeBarTypes
		energyBarBG.scrollFactor.set();
		energyBarBG.alpha = 0;
		energyBarBG.visible = false;
		energyBarBG.xAdd = -4;
		energyBarBG.yAdd = -4;
		energyBarBG.angle = 90;
		add(energyBarBG);

		energyBar = new FlxBar(energyBarBG.x, energyBarBG.y, RIGHT_TO_LEFT, Std.int(energyBarBG.width - 8), Std.int(energyBarBG.height - 8), this,
			'botEnergy', 0, 2);
		energyBar.scrollFactor.set();
		energyBar.numDivisions = 1000;
		energyBar.alpha = 0;
		energyBar.visible = false;
		energyBar.angle = 90;
		energyBar.createFilledBar(FlxColor.BLACK, FlxColor.WHITE);
		add(energyBar);
		energyBarBG.sprTracker = energyBar;

		energyTxt = new FlxText(FlxG.width * 0.81, FlxG.height / 2, 400, "", 20);
		energyTxt.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, CENTER, OUTLINE,FlxColor.BLACK);
		energyTxt.scrollFactor.set();
		energyTxt.alpha = 0;
		energyTxt.borderSize = 1.25;
		energyTxt.visible = false;
		add(energyTxt);

		energyBarBG.cameras = energyBar.cameras = energyTxt.cameras = [camHUD];

		#if mobile
		notes = new mobile.MobileNoteRenderGroup();
		#else
		notes = new FlxTypedGroup<Note>();
		#end
		#if mobile
		notes.active = !ClientPrefs.fastMobileNoteUpdates;
		#end

		#if mobile
		sustainNotes = new mobile.MobileNoteRenderGroup();
		#else
		sustainNotes = new FlxTypedGroup<Note>();
		#end
		#if mobile
		// Note updates are dispatched through a direct array walk after super.update.
		// Keep the group drawable/recyclable but skip FlxTypedGroup's callback pass.
		sustainNotes.active = !ClientPrefs.fastMobileNoteUpdates;
		#end
		// Draw sustain bodies first, then note heads over them; receptors stay in front.
		add(sustainNotes);
		add(notes);

		strumLineNotes = new FlxTypedGroup<StrumNote>();
		add(strumLineNotes);
		notes.visible = sustainNotes.visible = true; // Keep chart notes visible.

		add(grpNoteSplashes);
		add(grpHoldSplashes);

		if(ClientPrefs.timeBarType == 'Song Name' && ClientPrefs.timeBarStyle == 'VS Impostor')
		{
			timeTxt.size = 14;
		}

		var splash:NoteSplash = new NoteSplash(100, 100, 0);
		grpNoteSplashes.add(splash);
		splash.alpha = 0.0001;

		SustainSplash.startCrochet = Conductor.stepCrochet;
		SustainSplash.frameRate = Math.floor(24 / 100 * SONG.bpm);
		var splash:SustainSplash = new SustainSplash();
		grpHoldSplashes.add(splash);
		splash.visible = true;
		splash.alpha = 0.0001;

		playerStrums = new FlxTypedGroup<StrumNote>();
		opponentStrums = new FlxTypedGroup<StrumNote>();

		// trace ('Loading chart...');

		if (dad.flixelTrail && dad.trailLength != null && dad.trailDelay != null && dad.trailAlpha != null && dad.trailDiff != null)
		{
			var dadTrail = new FlxTrail(dad, null, dad.trailLength, dad.trailDelay, dad.trailAlpha,
				dad.trailDiff); // nice //target, graphic, length, delay, alpha, diff
			insert(members.indexOf(dadGroup) - 1, dadTrail);
		}

		if (boyfriend.flixelTrail && boyfriend.trailLength != null && boyfriend.trailDelay != null && boyfriend.trailAlpha != null
			&& boyfriend.trailDiff != null)
		{
			var bfTrail = new FlxTrail(boyfriend, null, boyfriend.trailLength, boyfriend.trailDelay, boyfriend.trailAlpha, boyfriend.trailDiff); // nice
			insert(members.indexOf(boyfriendGroup) - 1, bfTrail);
		}
		generateSong(startOnTime);

		callOnLuas('onCreate');

		if (SONG.event7 == null || SONG.event7 == '') SONG.event7 == 'None';

		if (curSong.toLowerCase() == "guns") // added this to bring back the old 2021 fnf vibes, i wish the fnf fandom revives one day :(
		{
			final randomVar:Int = (ClientPrefs.noGunsRNG) ? 8 : Std.random(15);
			// trace(randomVar);
			if (randomVar == 8)
			{
				trace('AWW YEAH, ITS ASCENDING TIME');
				tankmanAscend = true;
			}
		}

		camFollow = FlxPoint.get();
		camFollowPos = new FlxObject();

		snapCamFollowToPos(camPos.x, camPos.y);
		camPos.put();

		if (prevCamFollow != null)
		{
			camFollow = prevCamFollow;
			prevCamFollow = null;
		}
		if (prevCamFollowPos != null)
		{
			camFollowPos = prevCamFollowPos;
			prevCamFollowPos = null;
		}
		add(camFollowPos);
		if (!ClientPrefs.charsAndBG) _defaultCamZoom = 100;
		else
		{
			FlxG.camera.follow(camFollowPos, LOCKON, 1);
			FlxG.camera.zoom = defaultCamZoom;
			FlxG.camera.snapToTarget();

			FlxG.worldBounds.set(0, 0, FlxG.width, FlxG.height);
		}
		moveCameraSection();

		msTxt = new MSText(camHUD);
		insert(members.indexOf(strumLineNotes), msTxt);

		judgeTxt = new JudgeText(camHUD);
		add(judgeTxt);

		switch(ClientPrefs.healthBarStyle)
		{
			case 'Dave Engine':
				healthBarBG = new AttachedSprite('DnBHealthBar');

			case 'Doki Doki+':
				healthBarBG = new AttachedSprite('dokiHealthBar');

			default:
				healthBarBG = new AttachedSprite('healthBar');
		}

		healthBarBG.y = FlxG.height * 0.89;
		healthBarBG.screenCenter(X);
		healthBarBG.scrollFactor.set();
		healthBarBG.visible = !ClientPrefs.hideHud;
		healthBarBG.xAdd = -4;
		healthBarBG.yAdd = -4;
		add(healthBarBG);
		if(ClientPrefs.downScroll) healthBarBG.y = 0.11 * FlxG.height;

		healthBar = new FlxBar(healthBarBG.x + 4, healthBarBG.y + 4, RIGHT_TO_LEFT, Std.int(healthBarBG.width - 8), Std.int(healthBarBG.height - 8), this,
			'displayedHealth', 0, maxHealth);
		healthBar.scrollFactor.set();
		healthBar.visible = !ClientPrefs.hideHud;
		healthBar.alpha = ClientPrefs.healthBarAlpha;
		insert(members.indexOf(healthBarBG), healthBar);
		healthBarBG.sprTracker = healthBar;

		iconP1 = new HealthIcon(boyfriend.healthIcon, true);
		iconP1.y = healthBar.y - 75;
		iconP1.visible = !ClientPrefs.hideHud;
		iconP1.alpha = ClientPrefs.healthBarAlpha;
		add(iconP1);

		iconP2 = new HealthIcon(dad.healthIcon, false);
		iconP2.y = healthBar.y - 75;
		iconP2.visible = !ClientPrefs.hideHud;
		iconP2.alpha = ClientPrefs.healthBarAlpha;
		add(iconP2);
		reloadHealthBarColors(dad.healthColorArray, boyfriend.healthColorArray);

		if (ClientPrefs.smoothHealth) healthBar.numDivisions = Std.int(healthBar.width);

		if (SONG.player1.startsWith('bf') || SONG.player1.startsWith('boyfriend')) {
			final iconToChange:String = switch (ClientPrefs.bfIconStyle){
				case 'VS Nonsense V2': 'bfnonsense';
				case 'Doki Doki+': 'bfdoki';
				case 'Leather Engine': 'bfleather';
				case "Mic'd Up": 'bfmup';
				case "FPS Plus": 'bffps';
				case "OS 'Engine'": 'bfos';
				default: 'bf';
			}
			if (iconToChange != 'bf')
				iconP1.changeIcon(iconToChange);
		}

		if (ClientPrefs.timeBarType == 'Disabled') {
			timeBarBG.destroy();
			timeBar.destroy();
		}

		//figured i'd optimize the code for the enginewatermark creation. after all a lot of lines here were mostly the same

		EngineWatermark = new FlxText(4,FlxG.height * 0.9 + 50,0,"", 16);
		EngineWatermark.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, RIGHT, OUTLINE,FlxColor.BLACK);
		EngineWatermark.scrollFactor.set();
		EngineWatermark.text = SONG.song;
		add(EngineWatermark);

		switch(ClientPrefs.watermarkStyle)
		{
			case 'Vanilla': EngineWatermark.text = SONG.song + " " + CoolUtil.difficultyString() + " | JSE " + MainMenuState.psychEngineJSVersion;
			case 'Forever Engine':
				EngineWatermark.text = "JS Engine v" + MainMenuState.psychEngineJSVersion;
				EngineWatermark.x = FlxG.width - EngineWatermark.width - 5;
			case 'JS Engine':
				if (!ClientPrefs.downScroll) EngineWatermark.y = FlxG.height * 0.1 - 70;
				EngineWatermark.text = "Playing " + SONG.song + " on " + CoolUtil.difficultyString() + " - JSE v" + MainMenuState.psychEngineJSVersion;
			case 'Dave Engine':
				EngineWatermark.setFormat(Paths.font("comic.ttf"), 16, FlxColor.WHITE, RIGHT, OUTLINE,FlxColor.BLACK);
				EngineWatermark.text = SONG.song;
				EngineWatermark.y = healthBar.y + 50;

			default:
		}

		if (ClientPrefs.watermarkStyle == 'Hide' && EngineWatermark != null) EngineWatermark.visible = false;

		// TODO: cleanup playstate, by moving most of this and other duplicate functions like healthbop, etc
		scoreTxt = new FlxText(0, healthBarBG.y + 50, FlxG.width, "", 20);
		scoreTxt.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, CENTER, OUTLINE,FlxColor.BLACK);
		scoreTxt.scrollFactor.set();
		scoreTxt.borderSize = 1;
		scoreTxt.visible = !ClientPrefs.hideHud;
		add(scoreTxt);

		var style:String = ClientPrefs.scoreStyle;
		var dadColors:Array<Int> = CoolUtil.getHealthColors(dad);

		// Configuration for each style
		var styleSettings = { // profiency using typedefs
			'JS Engine': {
				font: "vcr.ttf", size: 18, color: FlxColor.fromRGB(dadColors[0], dadColors[1], dadColors[2]),
				yOffset: null, borderSize: 2, xOverride: null
			},
			'Dave Engine': {
				font: "comic.ttf", size: 20, color: FlxColor.WHITE,
				yOffset: 40, borderSize: 1.25, xOverride: null
			},
			'Psych Engine': {
				font: "vcr.ttf", size: 20, color: FlxColor.WHITE,
				yOffset: 36, borderSize: 1.25, xOverride: null
			},
			'VS Impostor': {
				font: "vcr.ttf", size: 20, color: FlxColor.fromRGB(dadColors[0], dadColors[1], dadColors[2]),
				yOffset: 36, borderSize: 1.25, xOverride: null
			},
			'Doki Doki+': {
				font: "Aller_rg.ttf", size: 20, color: FlxColor.WHITE,
				yOffset: 48, borderSize: 1.25, xOverride: null
			},
			'TGT V4': {
				font: "calibri.ttf", size: 20, color: FlxColor.WHITE,
				yOffset: 48, borderSize: 1.25, xOverride: null
			},
			'Forever Engine': {
				font: "vcr.ttf", size: 18, color: FlxColor.WHITE,
				yOffset: 40, borderSize: 1.25, xOverride: null
			},
			'Vanilla': {
				font: "vcr.ttf", size: 16, color: FlxColor.WHITE,
				yOffset: 30, borderSize: 1.25, xOverride: 200
			}
		};

		// Apply settings if style is in the map
		if (Reflect.hasField(styleSettings, style)) {
			final s = Reflect.getProperty(styleSettings, style);
			if (s.yOffset != null) scoreTxt.y = healthBarBG.y + s.yOffset;
			if (s.xOverride != null) scoreTxt.x = s.xOverride;
			scoreTxt.setFormat(Paths.font(s.font), s.size, s.color, CENTER, OUTLINE, FlxColor.BLACK);
			scoreTxt.borderSize = s.borderSize;
			if (style == 'Forever Engine' || style == 'Vanilla') updateScore();
		}

		style = null;

		if (!ClientPrefs.charsAndBG) {
			remove(dadGroup);
			remove(boyfriendGroup);
			remove(gfGroup);
			gfGroup.destroy();
			dadGroup.destroy();
			boyfriendGroup.destroy();
		}

		renderedTxt = new FlxText(0, healthBarBG.y - 50, FlxG.width, "", 32);
		renderedTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		renderedTxt.scrollFactor.set();
		renderedTxt.borderSize = 1.25;
		renderedTxt.cameras = [camHUD];
		renderedTxt.visible = ClientPrefs.showRendered;

		if (ClientPrefs.downScroll) renderedTxt.y = healthBar.y + 50;
		if (ClientPrefs.scoreStyle == 'VS Impostor') renderedTxt.y = healthBar.y + (ClientPrefs.downScroll ? 100 : -100);
		add(renderedTxt);

		//create default botplay text
		botplayTxt = new FlxText(400, timeBarBG.y + 55, FlxG.width - 800, "BOTPLAY", 32);
		botplayTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		botplayTxt.scrollFactor.set();
		botplayTxt.borderSize = 1.25;
		botplayTxt.visible = cpuControlled && (!ClientPrefs.hideHud && ClientPrefs.botTxtStyle != 'Hide');
		add(botplayTxt);
		if (ClientPrefs.downScroll)
			botplayTxt.y = timeBarBG.y - 78;

		// just because, people keep making issues about it
		try{
			var botStyle = ClientPrefs.botTxtStyle;
			switch(botStyle)
			{
				case 'Vanilla': //Do nothing.
				case 'JS Engine':
					botplayTxt.text = 'Botplay Mode';
					botplayTxt.borderSize = 1.5;

				case 'Doki Doki+':
					botplayTxt.setFormat(Paths.font("Aller_rg.ttf"), 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
				case 'TGT V4':
					botplayTxt.setFormat(Paths.font("calibri.ttf"), 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
				case 'Dave Engine':
					botplayTxt.setFormat(Paths.font("comic.ttf"), 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
				case 'VS Impostor':
					botplayTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.fromRGB(dadColors[0], dadColors[1], dadColors[2]), CENTER, OUTLINE, FlxColor.BLACK);
			}
		}
		catch(e){
			trace("Failed to display/create botplayTxt: " + e);
		}
		if (botplayTxt != null){
			if (!cpuControlled && practiceMode) {
				botplayTxt.text = 'Practice Mode';
				botplayTxt.visible = true;
			}
		}

		if (ClientPrefs.hideHud) {
			final hudItems:Array<Dynamic> = [scoreTxt, botplayTxt, healthBarBG, healthBar, iconP2, iconP1, timeBarBG, timeBar, timeTxt];
			for (item in hudItems) if (item != null) item.visible = false;
		}

		strumLineNotes.cameras = [camHUD];
		grpNoteSplashes.cameras = [camHUD];
		grpHoldSplashes.cameras = [camHUD];
		sustainNotes.cameras = [camHUD];
		notes.cameras = [camHUD];
		healthBar.cameras = [camHUD];
		healthBarBG.cameras = [camHUD];
		iconP1.cameras = [camHUD];
		iconP2.cameras = [camHUD];
		if (EngineWatermark != null) EngineWatermark.cameras = [camHUD];
		if (scoreTxt != null) scoreTxt.cameras = [camHUD];
		if (botplayTxt != null) botplayTxt.cameras = [camHUD];
		timeBar.cameras = [camHUD];
		timeBarBG.cameras = [camHUD];
		timeTxt.cameras = [camHUD];
		popUpGroup.cameras = [camHUD];

		startingSong = true;
		MusicBeatState.windowNameSuffix = " - " + SONG.song + " " + (isStoryMode ? "(Story Mode)" : "(Freeplay)");

		#if LUA_ALLOWED
		for (notetype in noteTypeMap.keys())
		{
			startLuasOnFolder('custom_notetypes/' + notetype + '.lua');
		}
		for (event in eventPushedMap.keys())
		{
			startLuasOnFolder('custom_events/' + event + '.lua');
		}
		#end
		noteTypeMap.clear();
		noteTypeMap = null;
		eventPushedMap.clear();
		eventPushedMap = null;

		if(eventNotes.length > 1)
		{
			for (event in eventNotes) event.strumTime -= eventNoteEarlyTrigger(event);
			if (!eventNotesAreSorted()) eventNotes.sort(sortByTime);
		}

		// SONG SPECIFIC SCRIPTS
		#if LUA_ALLOWED
		var filesPushed:Array<String> = [];
		var foldersToCheck:Array<String> = [Paths.getPreloadPath('data/' + Paths.formatToSongPath(SONG.song) + '/')];

		#if MODS_ALLOWED
		foldersToCheck.insert(0, Paths.mods('data/' + Paths.formatToSongPath(SONG.song) + '/'));
		if(Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
			foldersToCheck.insert(0, Paths.mods(Mods.currentModDirectory + '/data/' + Paths.formatToSongPath(SONG.song) + '/'));

		for(mod in Mods.getGlobalMods())
			foldersToCheck.insert(0, Paths.mods(mod + '/data/' + Paths.formatToSongPath(SONG.song) + '/' ));// using push instead of insert because these should run after everything else
		#end

		for (folder in foldersToCheck)
		{
			if(FileSystem.exists(folder))
			{
				for (file in FileSystem.readDirectory(folder))
				{
					if(file.endsWith('.lua') && !filesPushed.contains(file))
					{
						new FunkinLua(folder + file);
						filesPushed.push(file);
					}
				}
			}
		}
		#end

		#if mobile
		#if !FLX_NO_RENDER_ORDER
		#if LUA_ALLOWED
		if (luaArray.length == 0)
		{
		#else
		{
		#end
			// Note order is maintained explicitly by bucketSortNotes(). With no
			// Lua modcharts to set custom renderOrder values, Flixel's per-frame
			// renderOrder sort is redundant and very expensive on dense charts.
			notes.zIndexesAllowed = false;
			sustainNotes.zIndexesAllowed = false;
		}
		#end
		#end

		RecalculateRating();

		if(!ClientPrefs.controllerMode)
		{
			FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
			FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, onKeyRelease);
		}

		//PRECACHING THINGS THAT GET USED FREQUENTLY TO AVOID LAGSPIKES
		if (hitSoundString != "none")
			hitsound = FlxG.sound.load(Paths.sound("hitsounds/" + Std.string(hitSoundString).toLowerCase()));
		if(ClientPrefs.hitsoundVolume > 0) Paths.sound('hitsound');
		hitsound.volume = ClientPrefs.hitsoundVolume;
		hitsound.pitch = playbackRate;
		for (i in 1...4) Paths.sound('missnote$i');
		Paths.image('alphabet');

		if (PauseSubState.songName != null)
			Paths.music(PauseSubState.songName);
		else if(ClientPrefs.pauseMusic != 'None')
			Paths.music(Paths.formatToSongPath(ClientPrefs.pauseMusic));

		cacheCountdown();
		cachePopUpScore();

		startCallback();

		resetRPC();
		callOnLuas('onCreatePost');
		stagesFunc(function(stage:BaseStage) stage.createPost());

		super.create();
		#if mobile
		// Release unused graphics now, but leave expensive heap compaction to idle/menu time.
		Paths.clearUnusedMemory(false);
		#else
		Paths.clearUnusedMemory();
		#end

		startingTime = haxe.Timer.stamp();
	}

	#if SHADERS_ALLOWED
	public var runtimeShaders:Map<String, Array<String>> = new Map<String, Array<String>>();
	public function createRuntimeShader(shaderName:String):ErrorHandledRuntimeShader
	{
		if(!ClientPrefs.shaders) return new ErrorHandledRuntimeShader(shaderName);

		#if (MODS_ALLOWED && SHADERS_ALLOWED)
		if(!runtimeShaders.exists(shaderName) && !initLuaShader(shaderName))
		{
			FlxG.log.warn('Shader $shaderName is missing!');
			return new ErrorHandledRuntimeShader(shaderName);
		}

		var arr:Array<String> = runtimeShaders.get(shaderName);
		return new ErrorHandledRuntimeShader(shaderName, arr[0], arr[1]);
		#else
		FlxG.log.warn("Platform unsupported for Runtime Shaders!");
		return null;
		#end
	}

	public function initLuaShader(name:String)
	{
		if(!ClientPrefs.shaders) return false;

		if(runtimeShaders.exists(name))
		{
			FlxG.log.warn('Shader $name was already initialized!');
			return true;
		}

		var foldersToCheck:Array<String> = [Paths.mods('shaders/')];
		if(Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
			foldersToCheck.insert(0, Paths.mods(Mods.currentModDirectory + '/shaders/'));

		for(mod in Mods.getGlobalMods())
			foldersToCheck.insert(0, Paths.mods(mod + '/shaders/'));

		for (folder in foldersToCheck)
		{
			if(FileSystem.exists(folder))
			{
				var frag:String = folder + name + '.frag';
				var vert:String = folder + name + '.vert';
				var found:Bool = false;
				if(FileSystem.exists(frag))
				{
					frag = File.getContent(frag);
					found = true;
				}
				else frag = null;

				if (FileSystem.exists(vert))
				{
					vert = File.getContent(vert);
					found = true;
				}
				else vert = null;

				if(found)
				{
					runtimeShaders.set(name, [frag, vert]);
					//trace('Found shader $name!');
					return true;
				}
			}
		}
		FlxG.log.warn('Missing shader $name .frag AND .vert files!');
		return false;
	}
	#end

	inline function set_songSpeed(value:Float):Float
	{
		songSpeed = value;
		noteKillOffset = 350 / songSpeed;
		return value;
	}

	inline function set_playbackRate(value:Float):Float
	{
		#if FLX_PITCH
		if(generatedMusic)
		{
			vocals.pitch = opponentVocals.pitch = value;
			FlxG.sound.music.pitch = value;
		}
		playbackRate = value;
		FlxG.animationTimeScale = value;
		#if debug
		trace('Anim speed: ' + FlxG.animationTimeScale);
		#end
		Conductor.safeZoneOffset = (ClientPrefs.safeFrames / 60) * 1000 * value;
		setOnLuas('playbackRate', playbackRate);
		#else
		playbackRate = 1.0;
		#end
		return playbackRate;
	}

	inline function set_polyphony(value:Float, which:Int):Float
	{
		switch (which) {
		    case 0:
		        polyphonyOppo = value;
		        polyphonyBF = value;
		    case 1:
		        polyphonyOppo = value;
		    case 2:
		        polyphonyBF = value;
		    // just in case, as an anti-crash prevention maybe?
		    default:
				polyphonyOppo = value;
		        polyphonyBF = value;
		}
		return value;
	}

	inline function get_defaultCamZoom():Float
	{
		return _defaultCamZoom;
	}

	inline function set_defaultCamZoom(value:Float):Float
	{
		cameraTwn?.cancel();

		if (camZooming) {
			cameraTwn = FlxTween.tween(this, {_defaultCamZoom: value}, 2 / playbackRate / camZoomingDecay, {ease: FlxEase.expoOut, onComplete:
				function (twn:FlxTween) {
					cameraTwn = null;
				}
			});
		} else {
			_defaultCamZoom = value;
			cameraTwn = FlxTween.tween(FlxG.camera, {zoom: value}, 2 / playbackRate / camZoomingDecay, {ease: FlxEase.expoOut, onComplete:
				function (twn:FlxTween) {
					cameraTwn = null;
				}
			});
		}
		return value;
	}

	public function addTextToDebug(text:String, color:FlxColor) {
		#if LUA_ALLOWED
		var newText:DebugLuaText = luaDebugGroup.recycle(DebugLuaText);
		newText.text = text;
		newText.color = color;
		newText.disableTime = 6;
		newText.alpha = 1;
		newText.setPosition(10, 8 - newText.height);
   		newText.setFormat(Paths.font("old_windows.ttf"));
		luaDebugGroup.forEachAlive(function(spr:DebugLuaText) {
			spr.y += newText.height + 2;
		});
		luaDebugGroup.add(newText);

		Sys.println(text);
		#end
	}

	public function reloadHealthBarColors(leftColorArray:Array<Int>, rightColorArray:Array<Int>) {
		healthBar.createFilledBar(FlxColor.fromRGB(leftColorArray[0], leftColorArray[1], leftColorArray[2]),
		FlxColor.fromRGB(rightColorArray[0], rightColorArray[1], rightColorArray[2]));

		healthBar.updateBar();
	}

	public function addCharacterToList(newCharacter:String, type:Int) {
		switch(type) {
			case 0:
				if(!boyfriendMap.exists(newCharacter)) {
					var newBoyfriend:Boyfriend = new Boyfriend(0, 0, newCharacter);
					boyfriendMap.set(newCharacter, newBoyfriend);
					boyfriendGroup.add(newBoyfriend);
					startCharacterPos(newBoyfriend);
					newBoyfriend.alpha = 0.00001;
					startCharacterLua(newBoyfriend.curCharacter);
				}

			case 1:
				if(!dadMap.exists(newCharacter)) {
					var newDad:Character = new Character(0, 0, newCharacter);
					dadMap.set(newCharacter, newDad);
					dadGroup.add(newDad);
					startCharacterPos(newDad, true);
					newDad.alpha = 0.00001;
					startCharacterLua(newDad.curCharacter);
				}

			case 2:
				if(gf != null && !gfMap.exists(newCharacter)) {
					var newGf:Character = new Character(0, 0, newCharacter);
					newGf.scrollFactor.set(0.95, 0.95);
					gfMap.set(newCharacter, newGf);
					gfGroup.add(newGf);
					startCharacterPos(newGf);
					newGf.alpha = 0.00001;
					startCharacterLua(newGf.curCharacter);
				}
		}
	}

	function startCharacterLua(name:String)
	{
		#if LUA_ALLOWED
		var doPush:Bool = false;
		var luaFile:String = 'characters/$name.lua';
		#if MODS_ALLOWED
		if(FileSystem.exists(Paths.modFolders(luaFile))) {
			luaFile = Paths.modFolders(luaFile);
			doPush = true;
		} else {
			luaFile = Paths.getPreloadPath(luaFile);
			if(FileSystem.exists(luaFile)) {
				doPush = true;
			}
		}
		#else
		luaFile = Paths.getPreloadPath(luaFile);
		if(Assets.exists(luaFile)) {
			doPush = true;
		}
		#end

		if(doPush)
		{
			for (script in luaArray)
			{
				if(script.scriptName == luaFile) return;
			}
			if(doPush) new FunkinLua(luaFile);
		}
		#end
	}

	public function addShaderToCamera(cam:String,effect:Dynamic){//STOLE FROM ANDROMEDA	// actually i got it from old psych engine
		switch(cam.toLowerCase()) {
			case 'camhud' | 'hud':
				camHUD.addShader(effect.shader);
			case 'camother' | 'other':
				camOther.addShader(effect.shader);
			case 'camgame' | 'game':
				camGame.addShader(effect.shader);
			default:
				if(modchartSprites.exists(cam)) {
					Reflect.setProperty(modchartSprites.get(cam),"shader",effect.shader);
				} else if(modchartTexts.exists(cam)) {
					Reflect.setProperty(modchartTexts.get(cam),"shader",effect.shader);
				} else {
					var OBJ = Reflect.getProperty(PlayState.instance,cam);
					Reflect.setProperty(OBJ,"shader", effect.shader);
				}
		}
 	}

	public function removeShaderFromCamera(cam:String,effect:Dynamic){
		switch(cam.toLowerCase()) {
			case 'camhud' | 'hud':
				if(camHUD.removeShader(effect.shader))
				{
					trace("Removed shader successfully");
				}
				else
				{
					trace("Shader wasn't found");
				}
			case 'camother' | 'other':
				if(camOther.removeShader(effect.shader))
				{
					trace("Removed shader successfully");
				}
				else
				{
					trace("Shader wasn't found");
				}
			case 'camgame' | 'game':
				if(camGame.removeShader(effect.shader))
				{
					trace("Removed shader successfully");
				}
				else
				{
					trace("Shader wasn't found");
				}
			default:
				if(modchartSprites.exists(cam)) {
					Reflect.setProperty(modchartSprites.get(cam),"shader",null);
				} else if(modchartTexts.exists(cam)) {
					Reflect.setProperty(modchartTexts.get(cam),"shader",null);
				} else {
					var OBJ = Reflect.getProperty(PlayState.instance,cam);
					Reflect.setProperty(OBJ,"shader", null);
				}
			}
	}
	public function clearShaderFromCamera(cam:String){
		switch(cam.toLowerCase()) {
			case 'camhud' | 'hud':
				camHUD.filters = [];
			case 'camother' | 'other':
				camOther.filters = [];
			case 'camgame' | 'game':
				camGame.filters = [];
			default:
				camGame.filters = [];
		}
	}

	public function getLuaObject(tag:String, text:Bool=true):FlxSprite {
		if(modchartSprites.exists(tag)) return modchartSprites.get(tag);
		if(text && modchartTexts.exists(tag)) return modchartTexts.get(tag);
		if(variables.exists(tag)) return variables.get(tag);
		return null;
	}

	function startCharacterPos(char:Character, ?gfCheck:Bool = false) {
		if(gfCheck && char.curCharacter.startsWith('gf')) { //IF DAD IS GIRLFRIEND, HE GOES TO HER POSITION
			char.setPosition(GF_X, GF_Y);
			char.scrollFactor.set(0.95, 0.95);
			char.danceEveryNumBeats = 2;
		}
		char.x += char.positionArray[0];
		char.y += char.positionArray[1];
	}

	/***************/
	/*    VIDEO    */
	/***************/
	public var videoCutscene:VideoSprite = null;
	public function startVideo(name:String, ?library:String = null, ?callback:Void->Void = null, forMidSong:Bool = false, canSkip:Bool = true, loop:Bool = false, playOnLoad:Bool = true)
	{
		#if VIDEOS_ALLOWED
		inCutscene = true;
		canPause = false;

		var foundFile:Bool = false;
		var fileName:String = Paths.video(name, library);

		#if sys
		if (FileSystem.exists(fileName))
		#else
		if (OpenFlAssets.exists(fileName))
		#end
		foundFile = true;

		if (foundFile)
		{
			videoCutscene = new VideoSprite(fileName, forMidSong, canSkip, loop);

			// Finish callback
			if (!forMidSong)
			{
				function onVideoEnd()
				{
					if (generatedMusic && PlayState.SONG.notes[Std.int(curStep / 16)] != null && !endingSong && !isCameraOnForcedPos)
					{
						moveCameraSection();
						FlxG.camera.snapToTarget();
					}
					canPause = false;
					inCutscene = false;
					startAndEnd();
				}
				videoCutscene.finishCallback = (callback != null) ? callback.bind() : onVideoEnd;
				videoCutscene.onSkip = (callback != null) ? callback.bind() : onVideoEnd;
			}
			add(videoCutscene);

			if (playOnLoad)
				videoCutscene.videoSprite.play();
			return videoCutscene;
		}
		#if (LUA_ALLOWED)
		else addTextToDebug("Video not found: " + fileName, FlxColor.RED);
		#else
		else FlxG.log.error("Video not found: " + fileName);
		#end
		#else
		FlxG.log.warn('Platform not supported!');
		startAndEnd();
		#end
		return null;
	}

	public function startAndEnd()
	{
		if(endingSong)
			endSong();
		else
			startCountdown();
	}

	var dialogueCount:Int = 0;
	public var psychDialogue:DialogueBoxPsych;
	//You don't have to add a song, just saying. You can just do "startDialogue(dialogueJson);" and it should work
	public function startDialogue(dialogueFile:DialogueFile, ?song:String = null):Void
	{
		// TO DO: Make this more flexible, maybe?
		if(psychDialogue != null) return;

		if(dialogueFile.dialogue.length > 0) {
			inCutscene = true;
			psychDialogue = new DialogueBoxPsych(dialogueFile, song);
			psychDialogue.scrollFactor.set();
			if(endingSong) {
				psychDialogue.finishThing = function() {
					psychDialogue = null;
					endSong();
				}
			} else {
				psychDialogue.finishThing = function() {
					psychDialogue = null;
					startCountdown();
				}
			}
			psychDialogue.nextDialogueThing = startNextDialogue;
			psychDialogue.skipDialogueThing = skipDialogue;
			psychDialogue.cameras = [camHUD];
			add(psychDialogue);
		} else {
			FlxG.log.warn('Your dialogue file is badly formatted!');
			startAndEnd();
		}
	}

	public function changeTheSettingsBitch() {
		healthGain = ClientPrefs.getGameplaySetting('healthgain', 1);
		healthLoss = ClientPrefs.getGameplaySetting('healthloss', 1);
		hpDrainLevel = ClientPrefs.getGameplaySetting('drainlevel', 1);
		instakillOnMiss = ClientPrefs.getGameplaySetting('instakill', false);
		sickOnly = ClientPrefs.getGameplaySetting('onlySicks', false);
		practiceMode = ClientPrefs.getGameplaySetting('practice', false);
		cpuControlled = ClientPrefs.getGameplaySetting('botplay', false);
		opponentChart = ClientPrefs.getGameplaySetting('opponentplay', false);
		trollingMode = ClientPrefs.getGameplaySetting('thetrollingever', false);
		opponentDrain = ClientPrefs.getGameplaySetting('opponentdrain', false);
		randomMode = ClientPrefs.getGameplaySetting('randommode', false);
		flip = ClientPrefs.getGameplaySetting('flip', false);
		stairs = ClientPrefs.getGameplaySetting('stairmode', false);
		waves = ClientPrefs.getGameplaySetting('wavemode', false);
		oneK = ClientPrefs.getGameplaySetting('onekey', false);
		randomSpeedThing = ClientPrefs.getGameplaySetting('randomspeed', false);
		jackingtime = ClientPrefs.getGameplaySetting('jacks', 0);
		playbackRate = ClientPrefs.getGameplaySetting('songspeed', 1);
		songSpeedType = ClientPrefs.getGameplaySetting('scrolltype','multiplicative');

		switch(songSpeedType)
		{
			case "multiplicative":
				songSpeed = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed', 1);
			case "constant":
				songSpeed = ClientPrefs.getGameplaySetting('scrollspeed', 1);
		}

		ogSongSpeed = songSpeed;

		shouldDrainHealth = (opponentDrain || (opponentChart ? boyfriend.healthDrain : dad.healthDrain));
		if (!opponentDrain && !Math.isNaN((opponentChart ? boyfriend : dad).drainAmount)) healthDrainAmount = opponentChart ? boyfriend.drainAmount : dad.drainAmount;
		if (!opponentDrain && !Math.isNaN((opponentChart ? boyfriend : dad).drainFloor)) healthDrainFloor = opponentChart ? boyfriend.drainFloor : dad.drainFloor;
	}

	var startTimer:FlxTimer;
	var finishTimer:FlxTimer = null;

	// For being able to mess with the sprites on Lua
	public var countdownReady:FlxSprite;
	public var countdownSet:FlxSprite;
	public var countdownGo:FlxSprite;
	public static var startOnTime:Float = 0;

	function cacheCountdown()
	{
		final introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
		final introImagesArray:Array<String> = switch(stageUI) {
			case "pixel": ['${stageUI}UI/ready-pixel', '${stageUI}UI/set-pixel', '${stageUI}UI/date-pixel'];
			case "normal": ["ready", "set" ,"go"];
			default: ['${stageUI}UI/ready', '${stageUI}UI/set', '${stageUI}UI/go'];
		}
		introAssets.set(stageUI, introImagesArray);
		final introAlts:Array<String> = introAssets.get(stageUI);
		for (asset in introAlts) Paths.image(asset);

		intro3 = new FlxSound().loadEmbedded(Paths.sound('intro3' + introSoundsSuffix));
		intro2 = new FlxSound().loadEmbedded(Paths.sound('intro2' + introSoundsSuffix));
		intro1 = new FlxSound().loadEmbedded(Paths.sound('intro1' + introSoundsSuffix));
		introGo = new FlxSound().loadEmbedded(Paths.sound('introGo' + introSoundsSuffix));
	}

	public static function formatNumber(number:Float):String //simplified number formatting
	{
		return (number < 10e11 ? FlxStringUtil.formatMoney(number, false) : CoolUtil.formatCompactNumber(number));
	}

	public function startCountdown():Void
	{
		if(startedCountdown) {
			callOnLuas('onStartCountdown');
			return;
		}

		inCutscene = false;
		final ret:Dynamic = callOnLuas('onStartCountdown');

		if (SONG.song.toLowerCase() == 'anti-cheat-song')
		{
			final secretsong:FlxSprite = new FlxSprite().loadGraphic(Paths.image('secretSong'));
			secretsong.antialiasing = ClientPrefs.globalAntialiasing;
			secretsong.scrollFactor.set();
			secretsong.setGraphicSize(Std.int(secretsong.width / FlxG.camera.zoom));
			secretsong.updateHitbox();
			secretsong.screenCenter();
			secretsong.cameras = [camGame];
			add(secretsong);
		}

		if(ret != FunkinLua.Function_Stop) {
			if (skipCountdown || startOnTime > 0) skipArrowStartTween = true;

			generateStaticArrows(0);
			generateStaticArrows(1);
			for (i in 0...opponentStrums.length) {
				setOnLuas('defaultOpponentStrumX' + i, opponentStrums.members[i].x);
				setOnLuas('defaultOpponentStrumY' + i, opponentStrums.members[i].y);
				if(bothSides) opponentStrums.members[i].visible = false;
			}
			for (i in 0...playerStrums.length) {
				setOnLuas('defaultPlayerStrumX' + i, playerStrums.members[i].x);
				setOnLuas('defaultPlayerStrumY' + i, playerStrums.members[i].y);
			}

			startedCountdown = true;
			Conductor.songPosition = -Conductor.crochet * 5;
			setOnLuas('startedCountdown', true);
			callOnLuas('onCountdownStarted');

			var swagCounter:Int = 0;

			if(startOnTime < 0) startOnTime = 0;

			if (startOnTime > 0) {
				clearNotesBefore(startOnTime);
				setSongTime(startOnTime - 350);
				return;
			}
			else if (skipCountdown)
			{
				setSongTime(0);
				return;
			}

			startTimer = new FlxTimer().start(Conductor.crochet / 1000 / playbackRate, function(tmr:FlxTimer)
			{
				if (ClientPrefs.charsAndBG) characterBopper(tmr.loopsLeft);

				final introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
				final introImagesArray:Array<String> = switch(stageUI) {
					case "pixel": ['${stageUI}UI/ready-pixel', '${stageUI}UI/set-pixel', '${stageUI}UI/date-pixel'];
					case "normal": ["ready", "set" ,"go"];
					default: ['${stageUI}UI/ready', '${stageUI}UI/set', '${stageUI}UI/go'];
				}
				introAssets.set(stageUI, introImagesArray);

				var introAlts:Array<String> = introAssets.get(stageUI);
				var antialias:Bool = ClientPrefs.globalAntialiasing;
				if(isPixelStage) {
					introAlts = introAssets.get('pixel');
					antialias = false;
				}

				var tick:Countdown = THREE;

				if (swagCounter > 0 && swagCounter < 4) createCountdownSprite(introAlts[swagCounter-1], antialias);

				switch (swagCounter)
				{
					case 0:
						intro3.volume = FlxG.sound.volume;
						intro3.play();
						tick = THREE;
					case 1:
						intro2.volume = FlxG.sound.volume;
						intro2.play();
						tick = TWO;
					case 2:
						intro1.volume = FlxG.sound.volume;
						intro1.play();
						tick = ONE;
					case 3:
						introGo.volume = FlxG.sound.volume;
						introGo.play();
						tick = GO;
						if (ClientPrefs.tauntOnGo && ClientPrefs.charsAndBG)
						{
							final charsToHey = [dad, boyfriend, gf];
							for (char in charsToHey)
							{
								if(char != null)
								{
									if (char.animOffsets.exists('hey') || char.animOffsets.exists('cheer'))
									{
										char.playAnim(char.animOffsets.exists('hey') ? 'hey' : 'cheer', true);
										char.specialAnim = true;
										char.heyTimer = 0.6;
									} else if (char.animOffsets.exists('singUP') && (!char.animOffsets.exists('hey') || !char.animOffsets.exists('cheer')))
									{
										char.playAnim('singUP', true);
										char.specialAnim = true;
										char.heyTimer = 0.6;
									}
								}
							}
						}
					case 4:
					tick = START;
					if (SONG.songCredit != null && SONG.songCredit.length > 0)
					{
						var creditsPopup:CreditsPopUp = new CreditsPopUp(FlxG.width, 200, SONG.song, SONG.songCredit);
						creditsPopup.cameras = [camHUD];
						creditsPopup.scrollFactor.set();
						creditsPopup.x = creditsPopup.width * -1;
						add(creditsPopup);

						FlxTween.tween(creditsPopup, {x: 0}, 0.5, {ease: FlxEase.backOut, onComplete: function(tweeen:FlxTween)
						{
							FlxTween.tween(creditsPopup, {x: creditsPopup.width * -1} , 1, {ease: FlxEase.backIn, onComplete: function(tween:FlxTween)
							{
								creditsPopup.destroy();
							}, startDelay: 3});
						}});
					}
				}

				for (group in [notes, sustainNotes]) group.forEachAlive(function(note:Note) {
					if(ClientPrefs.opponentStrums || !ClientPrefs.opponentStrums || middleScroll || !note.mustPress)
					{
						note.alpha *= 0.35;
					}
					if(ClientPrefs.opponentStrums || !ClientPrefs.opponentStrums || note.mustPress)
					{
						note.copyAlpha = false;
						note.alpha = note.multAlpha;
						if(middleScroll && !note.mustPress) {
							note.alpha *= 0.35;
						}
					}
				});
				stagesFunc(function(stage:BaseStage) stage.countdownTick(tick, swagCounter));
				callOnLuas('onCountdownTick', [swagCounter]);

				swagCounter += 1;
			}, 5);
		}
	}

	inline private function createCountdownSprite(image:String, antialias:Bool):FlxSprite
	{
		var spr:FlxSprite = new FlxSprite().loadGraphic(Paths.image(image));
		spr.cameras = [camHUD];
		spr.scrollFactor.set();
		spr.updateHitbox();

		if (PlayState.isPixelStage)
			spr.setGraphicSize(Std.int(spr.width * daPixelZoom));

		spr.screenCenter();
		spr.antialiasing = antialias;
		insert(members.indexOf(notes), spr);
		FlxTween.tween(spr, {"scale.x": 0, "scale.y": 0, alpha: 0}, Conductor.crochet / 1000 / playbackRate, {
			ease: FlxEase.cubeInOut,
			onComplete: function(twn:FlxTween)
			{
				remove(spr);
				spr.destroy();
			}
		});
		return spr;
	}

	public function addBehindGF(obj:FlxObject)
	{
		insert(members.indexOf(gfGroup), obj);
	}
	public function addBehindBF(obj:FlxObject)
	{
		insert(members.indexOf(boyfriendGroup), obj);
	}
	public function addBehindDad (obj:FlxObject)
	{
		insert(members.indexOf(dadGroup), obj);
	}

	public function clearNotesBefore(time:Float)
	{
		for (group in [notes, sustainNotes])
		{
			var i:Int = group.length - 1;
			while (i >= 0) {
				var daNote:Note = group.members[i];
				if(daNote != null && daNote.strumTime - 350 < time)
				{
					// A seek removes notes from both Flixel's group and the compact
					// mobile live list; otherwise the latter retains stale references.
					unregisterActiveChartNote(daNote);
					daNote.inNoteGroup = false;
					// A note can be queued for destruction and cleared by a seek in the
					// same frame. The per-note flag prevents the live counter decrementing twice.
					if (daNote.countsTowardLimit)
					{
						daNote.countsTowardLimit = false;
						if (limitNC > 0) limitNC--;
					}
					daNote.active = false;
					daNote.visible = false;
					daNote.ignoreNote = true;
					group.remove(daNote, true);
				}
				--i;
			}
		}
	}

	var comboInfo = ClientPrefs.showComboInfo;
	var showNPS = ClientPrefs.showNPS;
	var missString:String = '';
	public dynamic function updateScore(miss:Bool = false)
	{
		scoreTxtUpdateFrame++;
		if (!scoreTxt.visible || scoreTxt == null)
			return;
		//GAH DAYUM THIS IS MORE OPTIMIZED THAN BEFORE
		//No it's not
		var divider = switch (ClientPrefs.scoreStyle)
		{
			case 'Leather Engine': '~';
			case 'Forever Engine': '•';
			default: '|';
		}
		formattedScore = formatNumber(songScore);
		if (ClientPrefs.scoreStyle == 'JS Engine') formattedScore = formatNumber(shownScore);
		formattedSongMisses = formatNumber(songMisses);
		formattedCombo = formatNumber(combo);
		formattedNPS = formatNumber(nps);
		formattedMaxNPS = formatNumber(maxNPS);
		npsString = showNPS ? ' $divider ' + (cpuControlled && ClientPrefs.botWatermark ? 'Bot ' : '') + 'NPS/Max: ' + formattedNPS + '/' + formattedMaxNPS : '';
		accuracy = Highscore.floorDecimal(ratingPercent * 100, 2) + '%';
		fcString = ratingFC;
		missString = (!instakillOnMiss ? switch(ClientPrefs.scoreStyle)
		{
			case 'Kade Engine', 'VS Impostor': ' $divider Combo Breaks: ' + formattedSongMisses;
			case 'Doki Doki+': ' $divider Breaks: ' + formattedSongMisses;
			default:
				' $divider Misses: ' + formattedSongMisses;
		} : '');

		botText = cpuControlled && ClientPrefs.botWatermark ? ' $divider Botplay Mode' : '';

		if (cpuControlled && ClientPrefs.botWatermark)
			tempScore = 'Bot Score: ' + formattedScore + (comboInfo ? ' $divider Bot Combo: ' + formattedCombo : '') + npsString + botText;

		else switch (ClientPrefs.scoreStyle)
		{
			case 'Kade Engine', 'Doki Doki+':
				tempScore = 'Score: ' + formattedScore + missString + (comboInfo ? ' $divider Combo: ' + formattedCombo : '') + npsString + ' $divider Accuracy: ' + accuracy + ' $divider (' + fcString + ') ' + ratingName;

			case "Dave Engine":
				tempScore = 'Score: ' + formattedScore + missString + (comboInfo ? ' $divider Combo: ' + formattedCombo : '') + npsString + ' $divider Accuracy: ' + accuracy + ' $divider ' + fcString;

			case "Forever Engine":
				tempScore = 'Score: ' + formattedScore + ' $divider Accuracy: $accuracy ['  + fcString + ']' + missString + (comboInfo ? ' $divider Combo: ' + formattedCombo : '') + npsString + ' $divider Rank: ' + ratingName;

			case "Psych Engine", "JS Engine", "TGT V4":
				tempScore = 'Score: ' + formattedScore + missString + (comboInfo ? ' $divider Combo: ' + formattedCombo : '') + npsString + ' $divider Rating: ' + ratingName + (ratingName != '?' ? ' (${accuracy}) - $fcString' : '');

			case "Leather Engine":
				tempScore = '< Score: ' + formattedScore + missString + (comboInfo ? ' $divider Combo: ' + formattedCombo : '') + npsString + ' $divider Rating: ' + ratingName + (ratingName != '?' ? ' (${accuracy}) - $fcString' : '');

			case 'VS Impostor':
				tempScore = 'Score: ' + formattedScore + missString + (comboInfo ? ' $divider Combo: ' + formattedCombo : '') + npsString + ' $divider Accuracy: $accuracy ['  + fcString + ']';

			case 'Vanilla':
				tempScore = 'Score: ' + formattedScore;
		}

		final scoreLine:String = '${tempScore}\n';
		if (!ClientPrefs.skipUnchangedScoreTextWrites || scoreTxt.text != scoreLine)
			scoreTxt.text = scoreLine;

		#if LUA_ALLOWED
		if (luaArray.length > 0) callOnLuas('onUpdateScore', [miss]);
		#end
	}

	public function setSongTime(time:Float)
	{
		if(time < 0) time = 0;

		FlxG.sound.music.pause();
		pauseVocals();

		FlxG.sound.music.time = time;
		FlxG.sound.music.play();
		FlxG.sound.music.pitch = playbackRate;
		if (ffmpegMode) FlxG.sound.music.volume = 0;

		if (Conductor.songPosition <= vocals.length)
		{
			setVocalsTime(time);
			#if FLX_PITCH
			vocals.pitch = playbackRate;
			opponentVocals.pitch = playbackRate;
			#end
		}
		vocals.play();
		opponentVocals.play();
		if (ffmpegMode) vocals.volume = opponentVocals.volume = 0;
		Conductor.songPosition = time;
		if (time > 0) clearNotesBefore(time);
	}

	public function startNextDialogue() {
		dialogueCount++;
		callOnLuas('onNextDialogue', [dialogueCount]);
	}

	public function skipDialogue() {
		callOnLuas('onSkipDialogue', [dialogueCount]);
	}

	function startSong():Void
	{
		startingSong = false;

		var diff:String = (SONG.specialAudioName.length > 1 ? SONG.specialAudioName : CoolUtil.difficultyString()).toLowerCase();
		@:privateAccess
		if (!ffmpegMode) {
			FlxG.sound.playMusic(inst._sound, 1, false);
			FlxG.sound.music.onComplete = finishSong.bind();
			vocals.play();
			opponentVocals.play();
		} else {
			FlxG.sound.playMusic(inst._sound, 0, false);
			vocals.play(); vocals.volume = 0;
			opponentVocals.play(); opponentVocals.volume = 0;
		}
		if (!ffmpegMode && (!trollingMode || SONG.song.toLowerCase() != 'anti-cheat-song'))
			FlxG.sound.music.onComplete = finishSong.bind();

		FlxG.sound.music.pitch = playbackRate;
		vocals.pitch = opponentVocals.pitch = playbackRate;

		setSongTime(Math.max(0, startOnTime - 500) + Conductor.offset);
		startOnTime = 0;

		if(paused) {
			//trace('Oopsie doopsie! Paused sound');
			FlxG.sound.music.pause();
			pauseVocals();
		}
		curTime = Conductor.songPosition - ClientPrefs.noteOffset;
		songPercent = (curTime / songLength);

		stagesFunc(function(stage:BaseStage) stage.startSong());

		// Song duration in a float, useful for the time left feature
		songLength = FlxG.sound.music.length; //so that the timer won't just appear as 0

		if (ClientPrefs.timeBarType != 'Disabled') {
			timeBar.scale.x = 0.01;
			timeBarBG.scale.x = 0.01;
			FlxTween.tween(timeBar, {alpha: 1, "scale.x": 1}, 1, {ease: FlxEase.expoOut});
			FlxTween.tween(timeBarBG, {alpha: 1, "scale.x": 1}, 1, {ease: FlxEase.expoOut});
			FlxTween.tween(timeTxt, {alpha: 1}, 0.5, {ease: FlxEase.circOut});
		}

		if (scoreTxtUpdateFrame <= 4 && scoreTxt != null) updateScore();

		// TODO: Lock other note inputs
		if (oneK)
		{
			playerStrums.forEachAlive(function(daNote:FlxSprite)
			{
				if (daNote != playerStrums.members[firstNoteData])
				{
					FlxTween.cancelTweensOf(daNote);
					FlxTween.tween(daNote, {alpha: 0}, 0.7, {ease: FlxEase.expoOut});
				}
			});
			opponentStrums.forEachAlive(function(daNote:FlxSprite)
			{
				if (daNote != opponentStrums.members[firstNoteData])
				{
					FlxTween.cancelTweensOf(daNote);
					FlxTween.tween(daNote, {alpha: 0}, 0.7, {ease: FlxEase.expoOut});
				}
			});
			FlxG.sound.play(Paths.sound('FunnyVanish'));
		}

		#if DISCORD_ALLOWED
		if(autoUpdateRPC) {
			if (cpuControlled) detailsText = detailsText + ' (using a bot)';
			// Updating Discord Rich Presence (with Time Left)
			DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter(), true, songLength);
			if (ffmpegMode) {
				detailsText = 'Rendering a Song';
				DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter(), true, songLength);
			}
		}
		#end
		setOnLuas('songLength', songLength);
		callOnLuas('onSongStart');
	}

	var ogSongSpeed:Float = 0;
	public function lerpSongSpeed(num:Float, time:Float):Void
	{
		FlxTween.num(playbackRate, num, time, {onUpdate: function(tween:FlxTween){
			var ting = FlxMath.lerp(playbackRate, num, tween.percent);
			var ting2 = FlxMath.lerp(songSpeed, ogSongSpeed / playbackRate, tween.percent);
			if (ting != 0) //divide by 0 is a verry bad
				playbackRate = ting; //why cant i just tween a variable

			if (ting2 != 0)
				songSpeed = ogSongSpeed / playbackRate;

			setVocalsTime(Conductor.songPosition);
			if (!ffmpegMode) resyncVocals();
		}});
	}

	var stair:Int = 0;
	var firstNoteData:Int = 0;
	var assignedFirstData:Bool = false;
	private var noteTypeMap:Map<String, Bool> = new Map<String, Bool>();
	private var eventPushedMap:Map<String, Bool> = new Map<String, Bool>();
	private function generateSong(?startingPoint:Float = 0):Void
	{
		var offsetStart = (startingPoint > 0 ? 500 : 0);
		final chartStartTime:Float = startingPoint + offsetStart;
		charChangeIndex = 0;
		multiChangeIndex = 0;
		final startTime = haxe.Timer.stamp();

		songSpeedType = ClientPrefs.getGameplaySetting('scrolltype','multiplicative');

		switch(songSpeedType)
		{
			case "multiplicative":
				songSpeed = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed', 1);
			case "constant":
				songSpeed = ClientPrefs.getGameplaySetting('scrollspeed', 1);
		}

		ogSongSpeed = songSpeed;

		Conductor.changeBPM(SONG.bpm);

		curSong = SONG.song;

		var diff:String = (SONG.specialAudioName.length > 1 ? SONG.specialAudioName : CoolUtil.difficultyString()).toLowerCase();

		if (SONG.windowName != null && SONG.windowName != '')
			MusicBeatState.windowNamePrefix = SONG.windowName;

		vocals = new FlxSound();
		opponentVocals = new FlxSound();
		try
		{
			if (SONG.needsVoices)
			{
				var playerVocals = Paths.voices(curSong, diff, (boyfriend.vocalsFile == null || boyfriend.vocalsFile.length < 1) ? "Player" : boyfriend.vocalsFile);
				vocals.loadEmbedded(playerVocals != null ? playerVocals : Paths.voices(curSong, diff));

				var oppVocals = Paths.voices(curSong, diff, (dad.vocalsFile == null || dad.vocalsFile.length < 1) ? "Opponent" : dad.vocalsFile);
				if(oppVocals != null) opponentVocals.loadEmbedded(oppVocals);
			}
		}
		catch(e) {}

		vocals.pitch = opponentVocals.pitch = playbackRate;
		FlxG.sound.list.add(vocals);
		FlxG.sound.list.add(opponentVocals);
		inst = new FlxSound();
		try
		{
			inst.loadEmbedded(Paths.inst(SONG.song, diff));
		}
		catch (e:Dynamic) {
			trace('Error loading instrumental of song "' + SONG.song + '": ' + e.toString());
			inst.loadEmbedded(FlxAssets.getSound('flixel/sounds/beep'));
		}
		FlxG.sound.list.add(inst);

		final noteData:Array<SwagSection> = SONG.notes;

		final eventsToLoad:String = (SONG.specialEventsName.length > 1 ? SONG.specialEventsName : CoolUtil.difficultyString()).toLowerCase();

		final songName:String = Paths.formatToSongPath(SONG.song);
		final file:String = Paths.songEvents(songName, eventsToLoad);
		#if MODS_ALLOWED
		if (FileSystem.exists(Paths.json(file)) || FileSystem.exists(Paths.modsJson(file))) {
		#else
		if (OpenFlAssets.exists(file)) {
		#end
			var eventsData:Array<Dynamic> = Song.loadFromJson(Paths.songEvents(songName, eventsToLoad, true), songName).events;
			for (event in eventsData) //Event Notes
			{
				for (i in 0...event[1].length)
				{
					if (event[0] >= chartStartTime)
					{
						final eventValues = event[1][i];
						var subEvent:EventNote = {
							strumTime: event[0] + ClientPrefs.noteOffset,
							event: eventValues[0],
							value1: eventValues[1],
							value2: eventValues[2]
						};
						eventNotes.push(subEvent);
						eventPushed(subEvent);
					}
				}
			}
		}
		for (event in SONG.events) //Event Notes
		{
			for (i in 0...event[1].length)
			{
				if (event[0] >= chartStartTime)
				{
					final eventValues = event[1][i];
					var subEvent:EventNote = {
						strumTime: event[0] + ClientPrefs.noteOffset,
						event: eventValues[0],
						value1: eventValues[1],
						value2: eventValues[2]
					};
					eventNotes.push(subEvent);
					eventPushed(subEvent);
				}
			}
		}
		var currentBPMLol:Float = Conductor.bpm;
		var stepCrochet:Float = 15000 / currentBPMLol;
		var currentMultiplier:Float = 1;
		var gottaHitNote:Bool = false;
		var swagNote:PreloadedChartNote;
		var ghostNotesCleared:Int = 0;
		var lastCheckedNoteSkin:String = null;
		final jackCount:Int = jackingtime > 0 ? Std.int(jackingtime) : 0;
		// TODO: Optimize and clean up this mess, maybe split into functions
		// this is absolute spaghetti code
		for (section in noteData) {
			if (section.changeBPM) {
				currentBPMLol = section.bpm;
				stepCrochet = 15000 / currentBPMLol;
			}

			for (i in 0...section.sectionNotes.length)
			{
				final songNotes:Array<Dynamic> = section.sectionNotes[i];

				// Normalize dynamic chart fields once per source note. These values
				// are reused by note generation, ownership, sustain expansion and stats.
				final rawStrumTime:Float = songNotes[0];
				final rawLane:Dynamic = songNotes[1];
				final rawSustainLength:Float = songNotes[2];
				final rawNoteType:Dynamic = songNotes[3];

				if (rawLane == -1)
					continue;

				if (rawStrumTime >= chartStartTime) {
					final daStrumTime:Float = rawStrumTime;
					// Resolve dynamic chart metadata once per source note. Its sustain
					// segments and optional jack notes reuse these values.
					final noteTypeIsString:Bool = Std.isOfType(rawNoteType, String);
					final noteTypeIsBool:Bool = Std.isOfType(rawNoteType, Bool);
					final hurtNote:Bool = rawNoteType == 'Hurt Note';
					final gfSingNote:Bool = rawNoteType == 'GF Sing';
					final noAnimationNote:Bool = rawNoteType == 'No Animation';
					final altAnimationNote:Bool = rawNoteType == 'Alt Animation';
					final noteTypeName:Dynamic = noteTypeIsString ? rawNoteType : ChartingState.noteTypeList[rawNoteType];
					final normalAnimSuffix:String = (altAnimationNote || section.altAnim) ? '-alt' : '';
					final noteAnimSuffix:String = (normalAnimSuffix != '' || (noteTypeIsBool && rawNoteType == true)) ? '-alt' : '';
					var daNoteData:Int = 0;
					if (!assignedFirstData && oneK)
					{
						firstNoteData = Std.int(rawLane % 4);
						assignedFirstData = true;
					}
					if (!randomMode && !flip && !stairs && !waves) daNoteData = Std.int(rawLane % 4);

					if (oneK) daNoteData = firstNoteData;

					if (randomMode) daNoteData = FlxG.random.int(0, 3);

					if (flip) daNoteData = Std.int(Math.abs((rawLane % 4) - 3));

					if (stairs && !waves) {
						daNoteData = stair % 4;
						stair++;
					}

					if (waves) {
						switch (stair % 6) {
							case 0 | 1 | 2 | 3:
								daNoteData = stair % 6;
							case 4:
								daNoteData = 2;
							case 5:
								daNoteData = 1;
						}
						stair++;
					}

					gottaHitNote = (!opponentChart ? rawLane < 4 : rawLane > 3) ? section.mustHitSection : !section.mustHitSection;

					if ((bothSides || gottaHitNote) && rawNoteType != 'Hurt Note') {
						totalNotes += 1;
					}
					if (!bothSides && !gottaHitNote) {
						opponentNoteTotal += 1;
					}

					if (charChangeIndex < charChangeTimes.length && daStrumTime >= charChangeTimes[charChangeIndex])
					{
						switch (charChangeTypes[charChangeIndex])
						{
							case 0:
								var boyfriendToGrab:Boyfriend = boyfriendMap.get(charChangeNames[charChangeIndex]);
								if (boyfriendToGrab != null) bfNoteskin = boyfriendToGrab.noteskin;
							case 1:
								var dadToGrab:Character = dadMap.get(charChangeNames[charChangeIndex]);
								if (dadToGrab != null) dadNoteskin = dadToGrab.noteskin;
						}
						charChangeIndex++;
					}
					// Resolve the skin after any character-change event at this time.
					final noteSkinName:String = gottaHitNote ? bfNoteskin : dadNoteskin;

					if (multiChangeIndex < multiChangeEvents[0].length && daStrumTime >= multiChangeEvents[0][multiChangeIndex])
					{
						currentMultiplier = multiChangeEvents[1][multiChangeIndex];
						multiChangeIndex++;
					}

					swagNote = {
						strumTime: daStrumTime,
						noteData: daNoteData,
						mustPress: bothSides || gottaHitNote,
						oppNote: (opponentChart ? gottaHitNote : !gottaHitNote),
						noteType: noteTypeName,
						animSuffix: noteAnimSuffix,
						noteskin: noteSkinName,
						gfNote: gfSingNote || (section.gfSection && rawLane < 4),
						noAnimation: noAnimationNote,
						noMissAnimation: noAnimationNote,
						sustainLength: rawSustainLength,
						hitHealth: 0.023,
						missHealth: !hurtNote ? 0.0475 : 0.3,
						wasHit: false,
						hitCausesMiss: hurtNote,
						multSpeed: 1,
						multAlpha: 1,
						noteDensity: currentMultiplier,
						ignoreNote: hurtNote && gottaHitNote
					};
					// Charts usually keep the same skin for long runs of notes. Only
					// query/initialize the skin map when that skin actually changes.
					if (noteSkinName != lastCheckedNoteSkin)
					{
						lastCheckedNoteSkin = noteSkinName;
						if (!mobile.MobileOptimization.usePixelNoteSkin(isPixelStage) &&
							noteSkinName.length > 0 && !Paths.noteSkinFramesMap.exists(noteSkinName))
							inline Paths.initNote(noteSkinName);
					}

					// The map is only used as a set of unique note types; setting an
					// existing key is cheaper than a separate exists() lookup.
					noteTypeMap.set(swagNote.noteType, true);

					unspawnNotes.push(swagNote);

					if (jackCount > 0) {
						for (j in 0...jackCount) {
							final jackNote:PreloadedChartNote = {
								strumTime: swagNote.strumTime + (15000 / SONG.bpm) * (j + 1),
								noteData: swagNote.noteData,
								mustPress: swagNote.mustPress,
								oppNote: swagNote.oppNote,
								noteType: swagNote.noteType,
								animSuffix: normalAnimSuffix,
								noteskin: noteSkinName,
								gfNote: swagNote.gfNote,
								isSustainNote: false,
								isSustainEnd: false,
								parentST: 0,
								hitHealth: swagNote.hitHealth,
								missHealth: swagNote.missHealth,
								wasHit: false,
								multSpeed: 1,
								multAlpha: 1,
								noteDensity: currentMultiplier,
								hitCausesMiss: swagNote.hitCausesMiss,
								ignoreNote: swagNote.ignoreNote
							};
							unspawnNotes.push(jackNote);
						}
					}

					if (swagNote.sustainLength < 1) continue;

					final roundSus:Int = Math.round(swagNote.sustainLength / stepCrochet);
					if (roundSus > 0) {
						for (susNote in 0...roundSus + 1) {
							final sustainNote:PreloadedChartNote = {
								strumTime: daStrumTime + (stepCrochet * susNote),
								noteData: daNoteData,
								mustPress: bothSides || gottaHitNote,
								oppNote: (opponentChart ? gottaHitNote : !gottaHitNote),
								noteType: rawNoteType,
								animSuffix: normalAnimSuffix,
								noteskin: noteSkinName,
								gfNote: swagNote.gfNote,
								noAnimation: noAnimationNote,
								isSustainNote: true,
								isSustainEnd: susNote == roundSus,
								parentST: swagNote.strumTime,
								parentSL: swagNote.sustainLength,
								hitHealth: 0.023,
								missHealth: !hurtNote ? 0.0475 : 0.1,
								wasHit: false,
								multSpeed: 1,
								multAlpha: 1,
								noteDensity: currentMultiplier,
								hitCausesMiss: hurtNote,
								ignoreNote: hurtNote && swagNote.mustPress
							};
							unspawnNotes.push(sustainNote);
						}
					}
				} else {
					final gottaHitNote:Bool = ((rawLane < 4 && !opponentChart)
						|| (rawLane > 3 && opponentChart) ? section.mustHitSection : !section.mustHitSection);
					if ((bothSides || gottaHitNote) && rawNoteType != 'Hurt Note') {
						totalNotes += 1;
						combo += 1;
						totalNotesPlayed += 1;
					}
					if (!bothSides && !gottaHitNote) {
						opponentNoteTotal += 1;
						enemyHits += 1;
					}
				}
			}
			sectionsLoaded += 1;
			notesLoadedRN += section.sectionNotes.length;
			#if debug
			Sys.print('\rSection $sectionsLoaded loaded! (' + notesLoadedRN + ' notes)');
			#end
		}

		bfNoteskin = boyfriend.noteskin;
		dadNoteskin = dad.noteskin;

		if (ClientPrefs.noteColorStyle == 'Char-Based')
		{
			for (group in [notes, sustainNotes])
				for (note in group){
					if (note == null || !note.alive)
						continue;
					if (ClientPrefs.enableColorShader) note.updateRGBColors();
				}
		}
		// trace('["${SONG.song.toUpperCase()}" CHART INFO]: Ghost Notes Cleared: $ghostNotesCleared');
		sortChartNotesAdaptive();
		if (!eventNotesAreSorted()) eventNotes.sort(sortByTime);
		generatedMusic = true;

		sectionsLoaded = 0;

		final endTime = haxe.Timer.stamp();

		// A forced full collection here pauses the chart transition after all data
		// is prepared. Mobile can reclaim temporary parser data incrementally.
		#if !mobile
		System.gc();
		#end

		final elapsedTime = endTime - startTime;

		#if debug
		Sys.print('\nDone! \n\nTime taken: ' + CoolUtil.formatTime(elapsedTime * 1000) + "\nAverage NPS while loading: " + Math.floor(notesLoadedRN / elapsedTime));
		#end
		notesLoadedRN = 0;
	}

	// called only once per different event (Used for precaching)
	function eventPushed(event:EventNote) {
		switch (event.event)
		{
			case 'Change Character':
				var charType:Int = 0;
				switch(event.value1.toLowerCase()) {
					case 'gf' | 'girlfriend' | '1':
						charType = 2;
					case 'dad' | 'opponent' | '0':
						charType = 1;
					default:
						charType = Std.parseInt(event.value1);
						if(Math.isNaN(charType)) charType = 0;
				}
				charChangeTimes.push(event.strumTime);
				charChangeNames.push(event.value2);
				charChangeTypes.push(charType);
			case 'Change Note Multiplier':
				var noteMultiplier:Float = Std.parseFloat(event.value1);
				if (Math.isNaN(noteMultiplier))
					noteMultiplier = 1;

				multiChangeEvents[0].push(event.strumTime);
				multiChangeEvents[1].push(noteMultiplier);
		}
		eventPushedUnique(event);
		if(eventPushedMap.exists(event.event)) {
			return;
		}

		stagesFunc(function(stage:BaseStage) stage.eventPushed(event));
		if(!eventPushedMap.exists(event.event)) {
			eventPushedMap.set(event.event, true);
		}
	}

	function eventPushedUnique(event:EventNote) {
		switch(event.event) {
			case 'Change Character':
			if (ClientPrefs.charsAndBG)
			{
				var charType:Int = 0;
				switch(event.value1.toLowerCase()) {
					case 'gf' | 'girlfriend' | '1':
						charType = 2;
					case 'dad' | 'opponent' | '0':
						charType = 1;
					default:
						charType = Std.parseInt(event.value1);
						if(Math.isNaN(charType)) charType = 0;
				}

				var newCharacter:String = event.value2;
				addCharacterToList(newCharacter, charType);
			}
		}
		stagesFunc(function(stage:BaseStage) stage.eventPushedUnique(event));
	}

	function eventNoteEarlyTrigger(event:EventNote):Float {
		var returnedValue:Null<Float> = callOnLuas('eventEarlyTrigger', [event.event, event.value1, event.value2, event.strumTime], [], [0]);
		if(returnedValue != null && returnedValue != 0 && returnedValue != FunkinLua.Function_Continue) {
			return returnedValue;
		}

		switch(event.event) {
			case 'Kill Henchmen': //Better timing so that the kill sound matches the beat intended
				return 280; //Plays 280ms before the actual position
		}
		return 0;
	}

	private function sortChartNotesAdaptive():Void
	{
		final length:Int = unspawnNotes.length;
		if (length < 2) return;

		// Find already-sorted runs. The common chart path exits after one
		// linear scan; a few out-of-order runs are merged stably in O(n log r).
		final runBounds:Array<Int> = [0];
		var i:Int = 1;
		while (i < length)
		{
			if (unspawnNotes[i - 1].strumTime > unspawnNotes[i].strumTime)
			{
				runBounds.push(i);
				// Many runs: use the engine's general-purpose sort instead.
				if (runBounds.length > 8)
				{
					unspawnNotes.sort(sortByTime);
					return;
				}
			}
			i++;
		}

		if (runBounds.length == 1) return;
		runBounds.push(length);

		final buffer:Array<PreloadedChartNote> = [];
		buffer.resize(length);
		var bounds:Array<Int> = runBounds;
		while (bounds.length > 2)
		{
			final nextBounds:Array<Int> = [bounds[0]];
			var run:Int = 0;
			while (run < bounds.length - 1)
			{
				if (run + 2 < bounds.length)
				{
					final start:Int = bounds[run];
					final middle:Int = bounds[run + 1];
					final end:Int = bounds[run + 2];
					var left:Int = start;
					var right:Int = middle;
					var write:Int = start;

					// <= keeps equal-time notes in their original chart order.
					while (left < middle && right < end)
					{
						if (unspawnNotes[left].strumTime <= unspawnNotes[right].strumTime)
							buffer[write++] = unspawnNotes[left++];
						else
							buffer[write++] = unspawnNotes[right++];
					}
					while (left < middle) buffer[write++] = unspawnNotes[left++];
					while (right < end) buffer[write++] = unspawnNotes[right++];

					var copy:Int = start;
					while (copy < end)
					{
						unspawnNotes[copy] = buffer[copy];
						copy++;
					}
					nextBounds.push(end);
					run += 2;
				}
				else
				{
					nextBounds.push(bounds[run + 1]);
					run++;
				}
			}
			bounds = nextBounds;
		}
	}

	private function eventNotesAreSorted():Bool
	{
		var i:Int = 1;
		while (i < eventNotes.length)
		{
			if (eventNotes[i - 1].strumTime > eventNotes[i].strumTime) return false;
			i++;
		}
		return true;
	}

	function sortByTime(Obj1:Dynamic, Obj2:Dynamic):Int
	{
		final timeA:Float = Obj1.strumTime;
		final timeB:Float = Obj2.strumTime;
		return timeA < timeB ? -1 : (timeA > timeB ? 1 : 0);
	}

	function sortByShit(Obj1:Note, Obj2:Note):Int {
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1.strumTime, Obj2.strumTime);
	}

	public var skipArrowStartTween:Bool = false; //for lua
	private function generateStaticArrows(player:Int):Void
	{
		final strumLine:FlxPoint = FlxPoint.get(middleScroll ? STRUM_X_MIDDLESCROLL : STRUM_X, (ClientPrefs.downScroll) ? FlxG.height - 150 : 50);
		// All four receptors for this side use the same note skin.
		final noteSkinExists:Bool = Paths.fileExists("images/noteskins/" + (player == 0 ? dadNoteskin : bfNoteskin) + '.png', IMAGE);
		for (i in 0...4)
		{
			var targetAlpha:Float = 1;
			if (player < 1)
			{
				if(!ClientPrefs.opponentStrums) targetAlpha = 0;
				else if(middleScroll) targetAlpha = ClientPrefs.oppNoteAlpha;
			}


			var babyArrow:StrumNote = new StrumNote(strumLine.x, strumLine.y, i, player);
			babyArrow.downScroll = ClientPrefs.downScroll;
			if (noteSkinExists)
			{
				babyArrow.texture = "noteskins/" + (player == 0 ? dad.noteskin : boyfriend.noteskin);
				babyArrow.useRGBShader = false;
			}
			if (!isStoryMode && !skipArrowStartTween)
			{
				babyArrow.alpha = 0;
				FlxTween.tween(babyArrow, {alpha: targetAlpha}, 1/(Conductor.bpm/240) / playbackRate, {ease: FlxEase.circOut, startDelay: 0.5 + (0.2 * i) / (Conductor.bpm/240) / playbackRate});
			}
			else
			{
				babyArrow.alpha = targetAlpha;
			}

			if (player == 1)
			{
				if (!opponentChart || opponentChart && middleScroll) playerStrums.add(babyArrow);
				else opponentStrums.add(babyArrow);
			}
			else
			{
				if(middleScroll)
				{
					babyArrow.x += 310;
					if(i > 1) { //Up and Right
						babyArrow.x += FlxG.width / 2 + 25;
					}
				}
				if (!opponentChart || opponentChart && middleScroll) opponentStrums.add(babyArrow);
				else playerStrums.add(babyArrow);
			}

			strumLineNotes.add(babyArrow);
			babyArrow.postAddedToGroup();
		}
		strumLine.put();
	}

	override function openSubState(SubState:flixel.FlxSubState)
	{
		stagesFunc(function(stage:BaseStage) stage.openSubState(SubState));
		if (paused)
		{
			if (FlxG.sound.music != null)
			{
				FlxG.sound.music.pause();
				pauseVocals();
			}
			FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if(!tmr.finished) tmr.active = false);
			FlxTween.globalManager.forEach(function(twn:FlxTween) if(!twn.finished) twn.active = false);
		}

		super.openSubState(SubState);
	}

	public var canResync:Bool = true;
	override function closeSubState()
	{
		stagesFunc(function(stage:BaseStage) stage.closeSubState());
		if (paused)
		{
			if (FlxG.sound.music != null && !startingSong && canResync && !ffmpegMode)
			{
				resyncVocals();
			}

			FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if(!tmr.finished) tmr.active = true);
			FlxTween.globalManager.forEach(function(twn:FlxTween) if(!twn.finished) twn.active = true);
			paused = false;
			callOnLuas('onResume');
			resetRPC(startTimer != null && startTimer.finished);
		}

		super.closeSubState();
	}

	override public function onFocus():Void
	{
		try {if (health > 0 && !paused) resetRPC(Conductor.songPosition > 0.0);}
		catch(e) {};
		super.onFocus();
	}

	override public function onFocusLost():Void
	{
		#if DISCORD_ALLOWED
		try {if (health > 0 && !paused && autoUpdateRPC && FlxG.autoPause) DiscordClient.changePresence(detailsPausedText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());}
		catch(e) {};
		#end

		super.onFocusLost();
	}

	// Updating Discord Rich Presence.
	public var autoUpdateRPC:Bool = true; //performance setting for custom RPC things
	function resetRPC(?showTime:Bool = false)
	{
		#if DISCORD_ALLOWED
		if(!autoUpdateRPC) return;

		if (showTime)
			DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter(), true, songLength - Conductor.songPosition - ClientPrefs.noteOffset);
		else
			DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
		#end
	}

	function resyncVocals():Void
	{
		if(finishTimer != null || ffmpegMode) return;

		FlxG.sound.music.pitch = playbackRate;
		vocals.pitch = opponentVocals.pitch = playbackRate;
		if(!(Conductor.songPosition > 20 && FlxG.sound.music.time < 20))
		{
			pauseVocals();
			FlxG.sound.music.pause();

			if(FlxG.sound.music.time >= FlxG.sound.music.length)
				Conductor.songPosition = FlxG.sound.music.length;
			else
				Conductor.songPosition = FlxG.sound.music.time;

			setVocalsTime(Conductor.songPosition);

			FlxG.sound.music.play();
			for (i in [vocals, opponentVocals])
				if (i != null && i.time <= i.length) i.play();
		}
		else
		{
			while(Conductor.songPosition > 20 && FlxG.sound.music.time < 20)
			{
				FlxG.sound.music.time = Conductor.songPosition;
				setVocalsTime(Conductor.songPosition);

				FlxG.sound.music.play();
				for (i in [vocals, opponentVocals])
					if (i != null && i.time <= i.length) i.play();
			}
		}
	}

	public var paused:Bool = false;
	public var canReset:Bool = true;
	var startedCountdown:Bool = false;
	var canPause:Bool = true;

	public var takenTime:Float = haxe.Timer.stamp();
	public var totalRenderTime:Float = 0;

	var noteLimit = ClientPrefs.maxNotes;
	var limitNC = 0;
	// Large note groups do not need a full draw-order repair on every frame.
	var noteSortFrame:Int = 0;
	// Without modchart scripts, active notes keep their relative Y order during
	// normal playback. Re-sort only after membership or scroll-order changes.
	// Scripted charts retain the periodic sort because scripts may move notes.
	var noteSortDirty:Bool = true;
	var lastNoteSortOrder:Int = -1;
	// Reused lane buckets avoid quadratic cross-lane moves when dense charts append
	// notes in time order but with mixed note directions.
	var noteSortBuckets:Array<Array<Note>> = [[], [], [], [], [], [], [], [], [], [], [], [], [], [], [], []];
	// Reused merge buffer: only grows when a lane reaches a new high-water mark.
	var noteSortScratch:Array<Note> = [];
	public var amountOfRenderedNotes:Float = 0;
	public var maxRenderedNotes:Float = 0;
	public var skippedCount:Float = 0;
	public var maxSkipped:Float = 0;

	var canUseBotEnergy:Bool = false;
	var usingBotEnergy:Bool = false;
	var noEnergy:Bool = false;
	var holdingBotEnergyBind:Bool = false;
	var strumsHeld:Array<Bool> = [false, false, false, false];
	var strumHeldAmount:Int = 0;
	var holdArray:Array<Bool> = [false, false, false, false];
	var pressArray:Array<Bool> = [false, false, false, false];
	var releaseArray:Array<Bool> = [false, false, false, false];
	var notesBeingHit:Bool = false;
	var notesBeingMissed:Bool = false;
	var hitResetTimer:Float = 0;
	var missResetTimer:Float = 0;
	var botEnergyCooldown:Float = 0;
	var energyDrainSpeed:Float = 1;
	var energyRefillSpeed:Float = 1;

	private inline function updateCrossFadeGroup(group:FlxTypedGroup<CrossFade>, elapsed:Float):Void
	{
		if (group.length > 0)
		{
			group.active = true;
			group.update(elapsed);

			// Remove dead members with a reverse indexed pass, avoiding a closure
			// allocation and keeping splice-based removal safe.
			final members:Array<CrossFade> = group.members;
			var i:Int = members.length - 1;
			while (i >= 0)
			{
				final item:CrossFade = members[i];
				if (item != null && !item.alive) group.remove(item, true);
				i--;
			}
		}
		group.active = false;
	}

	private function syncMotionBlurShader(elapsed:Float):Void
	{
		if (camGame == null) return;

		final scrollX:Float = camGame.scroll.x;
		final scrollY:Float = camGame.scroll.y;
		final cameraMotionX:Float = motionBlurHasLastScroll ? motionBlurLastScrollX - scrollX : 0.0;
		final cameraMotionY:Float = motionBlurHasLastScroll ? motionBlurLastScrollY - scrollY : 0.0;

		motionBlurLastScrollX = scrollX;
		motionBlurLastScrollY = scrollY;
		motionBlurHasLastScroll = true;

		if (!ClientPrefs.motionBlur || !ClientPrefs.shaders)
		{
			if (motionBlurShaderAttached && motionBlurShader != null)
			{
				camGame.removeShader(motionBlurShader);
				motionBlurShaderAttached = false;
			}
			return;
		}

		if (motionBlurShader == null)
			motionBlurShader = new MotionBlurShader();

		final musicPlaying:Bool = FlxG.sound.music != null && FlxG.sound.music.playing;
		final safeElapsed:Float = Math.max(0.0, Math.min(0.05, elapsed));
		final strength:Float = Math.max(0.0, Math.min(12.0, ClientPrefs.motionBlurStrength));

		// FNF notes travel roughly 450 * songSpeed game pixels per second.
		// Combine that vertical movement with camera movement so the blur tracks
		// the visible motion instead of leaving a permanent static smear.
		var noteMotionY:Float = 0.0;
		if (musicPlaying && generatedMusic && !endingSong)
		{
			final travel:Float = Math.min(30.0, Math.abs(songSpeed) * safeElapsed * 450.0);
			noteMotionY = ClientPrefs.downScroll ? travel : -travel;
		}

		final motionX:Float = cameraMotionX;
		final motionY:Float = cameraMotionY + noteMotionY;
		final shouldAttach:Bool = musicPlaying && motionBlurShader.setMotion(motionX, motionY, strength, ClientPrefs.motionBlurQuality);

		if (shouldAttach && !motionBlurShaderAttached)
		{
			camGame.addShader(motionBlurShader);
			motionBlurShaderAttached = true;
		}
		else if (!shouldAttach && motionBlurShaderAttached)
		{
			camGame.removeShader(motionBlurShader);
			motionBlurShaderAttached = false;
		}
	}

	override public function update(elapsed:Float)
	{
		samplePerformanceFrame();
		#if mobile
		// dialogue/cutscenes need A/B, so they get the pad instead of the hitbox
		if (mobile.MobileControls.instance != null)
			mobile.MobileControls.instance.cutsceneMode = inCutscene;
		#end
		// Update each CrossFade group exactly once. They are inactive as children,
		// so super.update below will not traverse or update them a second time.
		updateCrossFadeGroup(grpCrossFade, elapsed);
		updateCrossFadeGroup(grpGFCrossFade, elapsed);
		updateCrossFadeGroup(grpBFCrossFade, elapsed);

		if (ffmpegMode) elapsed = 1 / ClientPrefs.targetFPS;
		syncMotionBlurShader(elapsed);
		if (screenshader.enabled)
		{
			if(disableTheTripperAt <= curStep || isDead)
				disableTheTripper = true;

			if(disableTheTripper)
			{
				screenshader.shader.waveAmplitude -= (elapsed / 2);
			}

			if (screenshader.shader.waveAmplitude > 0)
				screenshader.update(elapsed);
			else 
			{
				removeShaderFromCamera('camGame', screenshader);
				screenshader.enabled = false;
			}
			// FlxG.watch.addQuick("RainbowShaderAmp", screenshader.shader.waveAmplitude);
		}

		if (!cpuControlled && canUseBotEnergy)
		{
			if (controls.BOT_ENERGY_P && !noEnergy)
			{
				usingBotEnergy = true;
			}
			else
			{
				usingBotEnergy = false;
			}
			if (notesBeingHit && hitResetTimer >= 0)
			{
				health += elapsed / 2;
				hitResetTimer -= elapsed * playbackRate;
				if (hitResetTimer <= 0) notesBeingHit = false;
				if (missResetTimer > 0) missResetTimer -= 0.01 / (ClientPrefs.framerate / 60) * playbackRate;
			}
			if (notesBeingMissed && missResetTimer >= 0)
			{
				if (missResetTimer > 0.1) missResetTimer = 0.1;
				health -= missResetTimer / (ClientPrefs.framerate / 60) * playbackRate;
				missResetTimer -= elapsed * playbackRate;
				if (missResetTimer <= 0) notesBeingMissed = false;
			}
			if (usingBotEnergy)
				botEnergy -= (elapsed / 5) * strumHeldAmount * energyDrainSpeed * playbackRate;
			else
				botEnergy += (elapsed / 5) * energyRefillSpeed * playbackRate;

			if (botEnergy > 2) botEnergy = 2;

			if (botEnergy <= 0 && !noEnergy)
			{
				botEnergyCooldown = 1;
				noEnergy = true;
			}

			if (noEnergy)
			{
				botEnergyCooldown -= elapsed;
				if (botEnergyCooldown <= 0)
				{
					if (!controls.BOT_ENERGY_P)
						noEnergy = false;
				}
			}
		}

		// Reuse the complete HUD calculation while its inputs remain unchanged.
		// Scripted charts bypass this cache because they may edit HUD objects at runtime.
		var canCacheEnergyHud:Bool = ClientPrefs.cacheBotEnergyHud;
		#if LUA_ALLOWED
		if (luaArray.length > 0) canCacheEnergyHud = false;
		#end
		final sameEnergyHudInputs:Bool = canCacheEnergyHud && botEnergyHudCacheValid &&
			botEnergyHudCacheValue == botEnergy && botEnergyHudCacheHeight == FlxG.height;
		if (!sameEnergyHudInputs)
		{
			final energyColor:FlxColor = botEnergy > 1.8 ? 0xFF00BC12 : (botEnergy < 0.2 ? 0xFFC60000 : 0xFF0094FF);
			if (energyBar.color != energyColor) energyBar.color = energyColor;
			if (energyTxt.color != energyColor) energyTxt.color = energyColor;

			final energyText:String = botEnergy < 2 ? FlxMath.roundDecimal(botEnergy * 50, 0) + '%' : 'Full';
			if (energyTxt.text != energyText) energyTxt.text = energyText;

			final energyY:Float = (FlxG.height / 1.3) - (botEnergy * 50 * 4);
			if (energyTxt.y != energyY) energyTxt.y = energyY;

			botEnergyHudCacheValue = botEnergy;
			botEnergyHudCacheHeight = FlxG.height;
			botEnergyHudCacheValid = true;
		}

		#if LUA_ALLOWED
		if (luaArray.length > 0) callOnLuas('onUpdate', [elapsed]);
		#end
		super.update(elapsed);

		#if mobile
		// Prepare a small number of static stage/scene frames while the level
		// starts, spreading one-time frame work across updates instead of the
		// first visible gameplay draw.
		if (ClientPrefs.advancedMobileRenderer)
			mobileLevelWarmupIndex = mobile.MobileSpriteRenderer.prepareStaticMembers(members, mobileLevelWarmupIndex, length, 3);
		// Note.update normally runs through FlxTypedGroup.update. The groups are
		// inactive on mobile to avoid that generic callback traversal; reproduce
		// the same alive/active checks with tight indexed loops instead. Botplay's
		// Note.update exits immediately, so skip the entire pass while cpuControlled.
		if (ClientPrefs.fastMobileNoteUpdates && !cpuControlled)
		{
			updateMobileNoteGroup(sustainNotes, activeSustainChartNotes, elapsed);
			updateMobileNoteGroup(notes, activeChartNotes, elapsed);
		}
		#end

		if (tankmanAscend && curStep > 895 && curStep < 1151) camGame.zoom = 0.8;

		if(!inCutscene && ClientPrefs.charsAndBG) {
			final lerpVal:Float = CoolUtil.boundTo(elapsed * 2.4 * cameraSpeed * playbackRate, 0, 1);
			camFollowPos.setPosition(FlxMath.lerp(camFollowPos.x, camFollow.x, lerpVal), FlxMath.lerp(camFollowPos.y, camFollow.y, lerpVal));
			if (ClientPrefs.charsAndBG && !boyfriendIdled) {
				if(!startingSong && !endingSong && boyfriend.animation.curAnim != null && boyfriend.animation.curAnim.name.startsWith('idle')) {
					boyfriendIdleTime += elapsed;
					if(boyfriendIdleTime >= 0.15) { // Kind of a mercy thing for making the achievement easier to get as it's apparently frustrating to some playerss
						boyfriendIdled = true;
					}
				} else {
					boyfriendIdleTime = 0;
				}
			}
		}
		if (ClientPrefs.showNPS && (notesHitStartIndex < notesHitDateArray.length || oppNotesHitStartIndex < oppNotesHitDateArray.length)) {
			// Histories are appended in hit-time order. Advance cursors instead of
			// Array.splice(0, n), which copied every surviving sample on each frame.
			if (!ClientPrefs.cacheNpsWindowMath)
			{
				npsWindowCacheValue = 1000 * npsSpeedMult;
				npsWindowCacheValid = false;
			}
			else if (!npsWindowCacheValid || npsWindowCacheSpeed != npsSpeedMult)
			{
				npsWindowCacheSpeed = npsSpeedMult;
				npsWindowCacheValue = 1000 * npsSpeedMult;
				npsWindowCacheValid = true;
			}
			final npsWindow:Float = npsWindowCacheValue;
			final currentSongPosition:Float = Conductor.songPosition;

			while (notesHitStartIndex < notesHitDateArray.length)
			{
				final hitDate:Float = notesHitDateArray[notesHitStartIndex];
				if (!Math.isNaN(hitDate) && hitDate + npsWindow < currentSongPosition)
				{
					npsSum -= notesHitArray[notesHitStartIndex];
					notesHitStartIndex++;
				}
				else break;
			}
			notesHitStartIndex = compactNpsHistory(notesHitArray, notesHitDateArray, notesHitStartIndex);
			if (notesHitArray.length == 0) npsSum = 0;
			nps = npsSum;

			while (oppNotesHitStartIndex < oppNotesHitDateArray.length)
			{
				final hitDate:Float = oppNotesHitDateArray[oppNotesHitStartIndex];
				if (!Math.isNaN(hitDate) && hitDate + npsWindow < currentSongPosition)
				{
					oppNpsSum -= oppNotesHitArray[oppNotesHitStartIndex];
					oppNotesHitStartIndex++;
				}
				else break;
			}
			oppNotesHitStartIndex = compactNpsHistory(oppNotesHitArray, oppNotesHitDateArray, oppNotesHitStartIndex);
			if (oppNotesHitArray.length == 0) oppNpsSum = 0;
			oppNPS = oppNpsSum;

			if (oppNPS > maxOppNPS) {
				maxOppNPS = oppNPS;
			}
			if (nps > maxNPS) {
				maxNPS = nps;
			}

			if (scoreTxtUpdateFrame <= 8 && scoreTxt != null) updateScore();
		}

		if (scoreTxtUpdateFrame > 0) scoreTxtUpdateFrame = 0;
		if (popUpsFrame > 0) popUpsFrame = 0;
		if (missRecalcsPerFrame > 0) missRecalcsPerFrame = 0;
		for (i in 0...strumsHit.length) strumsHit[i] = false;
		for (i in 0...splashesPerFrame.length)
			if (splashesPerFrame[i] > 0) splashesPerFrame[i] = 0;

		if (hitImagesFrame > 0) hitImagesFrame = 0;

		if (lerpingScore) updateScore();
		if (shownScore != songScore && ClientPrefs.scoreStyle == 'JS Engine' && Math.abs(shownScore - songScore) >= 10) {
			shownScore = FlxMath.lerp(shownScore, songScore, 0.2 / ((!ffmpegMode ? ClientPrefs.framerate : targetFPS) / 60));
				lerpingScore = true; // Indicate that lerping is in progress
		} else {
			shownScore = songScore;
			lerpingScore = false;
			updateScore(); //Update scoreTxt one last time
		}

			if (!opponentChart) displayedHealth = ClientPrefs.smoothHealth ? FlxMath.lerp(displayedHealth, health, 0.1 / ((!ffmpegMode ? ClientPrefs.framerate : targetFPS) / 60)) : health;
			else displayedHealth = ClientPrefs.smoothHealth ? FlxMath.lerp(displayedHealth, maxHealth - health, 0.1 / ((!ffmpegMode ? ClientPrefs.framerate : targetFPS) / 60)) : maxHealth - health;

		setOnLuas('curDecStep', curDecStep);
		setOnLuas('curDecBeat', curDecBeat);

		if(botplayTxt != null && botplayTxt.visible && ClientPrefs.botTxtFade) {
			botplaySine += 180 * elapsed;
			botplayTxt.alpha = 1 - Math.sin((Math.PI * botplaySine) / 180 * playbackRate);
		}
		if(botplayTxt != null && cpuControlled && !botplayUsed) botplayUsed = true;

		if (controls.PAUSE && startedCountdown && canPause && !heyStopTrying)
		{
			final ret:Dynamic = callOnLuas('onPause', [], false);
			if(ret != FunkinLua.Function_Stop)
				openPauseMenu();
		}

		if (FlxG.keys.anyJustPressed(debugKeysChart) && !endingSong && !inCutscene)
		{
			if (SONG.event7 != null && SONG.event7 != "---" && SONG.event7 != '' && SONG.event7 != 'None')
			switch(SONG.event7)
				{
				case "---" | null | '' | 'None':
				if (!ClientPrefs.antiCheatEnable)
				{
				openChartEditor();
				}
				else
				{
				PlayState.SONG = Song.loadFromJson('Anti-cheat-song', 'Anti-cheat-song');
				LoadingState.loadAndSwitchState(PlayState.new);
				}
				case "Game Over":
					health = 0;
				case "Go to Song":
						PlayState.SONG = Song.loadFromJson(SONG.event7Value + (CoolUtil.difficultyString() == 'NORMAL' ? '' : '-' + CoolUtil.difficulties[storyDifficulty]), SONG.event7Value);
				LoadingState.loadAndSwitchState(PlayState.new);
				case "Close Game":
					System.exit(0);
				case "Play Video":
					updateTime = false;
					FlxG.sound.music.volume = 0;
					vocals.volume = opponentVocals.volume = 0;
					vocals.stop();
					opponentVocals.stop();
					FlxG.sound.music.stop();
					KillNotes();
					heyStopTrying = true;

					var bg = new FlxSprite(-FlxG.width, -FlxG.height).makeGraphic(FlxG.width * 3, FlxG.height * 3, FlxColor.BLACK);
					add(bg);
					bg.cameras = [camHUD];
					startVideo(SONG.event7Value, function() Sys.exit(0));
				}
			else if (!ClientPrefs.antiCheatEnable)
				{
					openChartEditor();
				}
				else
				{
					PlayState.SONG = Song.loadFromJson('Anti-cheat-song', 'Anti-cheat-song');
					LoadingState.loadAndSwitchState(PlayState.new);
				}
		}


		final iconP1Frame:Int = iconP1.animation.numFrames == 3
			? (healthBar.percent < 20 ? 1 : (healthBar.percent > 80 ? 2 : 0))
			: (healthBar.percent < 20 ? 1 : 0);
		if (!ClientPrefs.skipUnchangedIconFrameWrites || iconP1.animation.curAnim.curFrame != iconP1Frame)
			iconP1.animation.curAnim.curFrame = iconP1Frame;

		final iconP2Frame:Int = iconP2.animation.numFrames == 3
			? (healthBar.percent > 80 ? 1 : (healthBar.percent < 20 ? 2 : 0))
			: (healthBar.percent > 80 ? 1 : 0);
		if (!ClientPrefs.skipUnchangedIconFrameWrites || iconP2.animation.curAnim.curFrame != iconP2Frame)
			iconP2.animation.curAnim.curFrame = iconP2Frame;

		if (health > maxHealth)
			health = maxHealth;

		updateIconsScale(elapsed);
		updateIconsPosition();

		if (FlxG.keys.anyJustPressed(debugKeysCharacter) && !endingSong && !inCutscene) {
			canResync = false;
			persistentUpdate = false;
			paused = true;
			if(FlxG.sound.music != null) FlxG.sound.music.stop();
			if (vocals != null) vocals.stop();
			if (opponentVocals != null) opponentVocals.stop();
			#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
			FlxG.switchState(new CharacterEditorState(SONG.player2));
		}

		if (startedCountdown && !paused)
		{
			Conductor.songPosition += elapsed * 1000 * playbackRate;
			if (!ffmpegMode)
			{
				if (Conductor.songPosition > Conductor.offset)
				{
					Conductor.songPosition = FlxMath.lerp(FlxG.sound.music.time + Conductor.offset, Conductor.songPosition, Math.exp(-elapsed * 5));
					var timeDiff:Float = Math.abs((FlxG.sound.music.time + Conductor.offset) - Conductor.songPosition);
					if (timeDiff > 1000 * Math.max(playbackRate, 1))
						Conductor.songPosition = Conductor.songPosition + 1000 * FlxMath.signOf(timeDiff);
				}
				if (Conductor.songPosition < 200 && Math.abs(vocals.time - FlxG.sound.music.time) >= 20) setVocalsTime(FlxG.sound.music.time);
			}
		}

		if (startingSong)
		{
			if (startedCountdown && Conductor.songPosition >= 0)
				startSong();
			else if(!startedCountdown)
				Conductor.songPosition = -Conductor.crochet * 5;
		}
		else
		{
			if (!paused)
			{
				if(updateTime)
				{
					songPercent = (Conductor.songPosition - ClientPrefs.noteOffset) / songLength;

					if (Conductor.songPosition - lastUpdateTime >= 1.0)
					{
						lastUpdateTime = Conductor.songPosition;
						if (ClientPrefs.timeBarType != 'Song Name')
						{
							timeTxt.text = ClientPrefs.timeBarType.contains('Time Left') ? CoolUtil.getSongDuration(Conductor.songPosition, songLength) : CoolUtil.formatTime(Conductor.songPosition)
							+ (ClientPrefs.timeBarType.contains('Modern Time') ? ' / ' + CoolUtil.formatTime(songLength) : '');

							if (ClientPrefs.timeBarType == 'Song Name + Time')
								timeTxt.text = SONG.song + ' (' + CoolUtil.formatTime(Conductor.songPosition) + ' / ' + CoolUtil.formatTime(songLength) + ')';
						}

						if (cpuControlled && ClientPrefs.timeBarType != 'Song Name' && ClientPrefs.botWatermark) timeTxt.text += ' (Bot)';
					}
				}
				if(ffmpegMode) {
					if(!endingSong && Conductor.songPosition >= FlxG.sound.music.length - 20) {
						finishSong();
						endSong();
					}
				}
			}
		}

		if (camZooming)
		{
			if (ClientPrefs.cacheCameraDampingFactor)
			{
				final dampingFactor:Float = CoolUtil.boundTo(1 - (elapsed * 3.125 * camZoomingDecay * playbackRate), 0, 1);
				camBopFactor = FlxMath.lerp(0, camBopFactor, dampingFactor);
				camHUD.zoom = FlxMath.lerp(1, camHUD.zoom, dampingFactor);
			}
			else
			{
				camBopFactor = FlxMath.lerp(0, camBopFactor, CoolUtil.boundTo(1 - (elapsed * 3.125 * camZoomingDecay * playbackRate), 0, 1));
				camHUD.zoom = FlxMath.lerp(1, camHUD.zoom, CoolUtil.boundTo(1 - (elapsed * 3.125 * camZoomingDecay * playbackRate), 0, 1));
			}
		}
		FlxG.camera.zoom = defaultCamZoom + camBopFactor;

		// RESET = Quick Game Over Screen
		if (!ClientPrefs.noReset && controls.RESET && canReset && !inCutscene && startedCountdown && !endingSong && !heyStopTrying)
		{
			doDeathCheck(true);
			trace("RESET = True");
		}
		if (health <= 0) doDeathCheck();

		skippedCount = 0;

		final profileNotes:Bool = ClientPrefs.showRendered;
		final profT0:Float = profileNotes ? haxe.Timer.stamp() : 0;
		spawnNotes();
		if (profileNotes) profSpawn = (haxe.Timer.stamp() - profT0) * 1000;

		if (generatedMusic)
		{
			if(!inCutscene)
			{
				if(!cpuControlled) {
					keyShit();
				}
				else if (ClientPrefs.charsAndBG) playerDance();

				amountOfRenderedNotes = 0;
				final profT1:Float = profileNotes ? haxe.Timer.stamp() : 0;
				// Cache the side-specific strum arrays once per frame, not once per note.
				// This keeps the lane-oriented hot loop used by Threadripper/Strand without replacing Flixel notes.
				final playerStrumMembers:Array<StrumNote> = playerStrums.members;
				final opponentStrumMembers:Array<StrumNote> = opponentStrums.members;
				// Song position is stable for this frame in native gameplay. Snapshot it once
				// instead of resolving the static Conductor field for every rendered note.
				final frameSongPosition:Float = Conductor.songPosition;
				final frameDownScroll:Bool = ClientPrefs.downScroll;
				final frameCacheNoteDistance:Bool = ClientPrefs.cacheNoteDistance;

				// Mobile uses only currently spawned notes. Desktop and Lua/modchart
				// builds retain the full group path for complete compatibility.
				#if mobile
				#if LUA_ALLOWED
				final noteMembers:Array<Note> = luaArray.length > 0 ? notes.members : activeChartNotes;
				#else
				final noteMembers:Array<Note> = activeChartNotes;
				#end
				#else
				final noteMembers:Array<Note> = notes.members;
				#end
				final noteLength:Int = noteMembers.length;
				var noteIndex:Int = 0;
				while (noteIndex < noteLength)
				{
					final chartNote:Note = noteMembers[noteIndex];
					if (chartNote != null && chartNote.exists)
						updateNote(chartNote, playerStrumMembers, opponentStrumMembers, frameSongPosition, frameDownScroll, frameCacheNoteDistance);
					noteIndex++;
				}
				final profT2:Float = profileNotes ? haxe.Timer.stamp() : 0;

				#if mobile
				#if LUA_ALLOWED
				final sustainMembers:Array<Note> = luaArray.length > 0 ? sustainNotes.members : activeSustainChartNotes;
				#else
				final sustainMembers:Array<Note> = activeSustainChartNotes;
				#end
				#else
				final sustainMembers:Array<Note> = sustainNotes.members;
				#end
				final sustainLength:Int = sustainMembers.length;
				noteIndex = 0;
				while (noteIndex < sustainLength)
				{
					final sustainNote:Note = sustainMembers[noteIndex];
					if (sustainNote != null && sustainNote.exists)
						updateNote(sustainNote, playerStrumMembers, opponentStrumMembers, frameSongPosition, frameDownScroll, frameCacheNoteDistance);
					noteIndex++;
				}
				final profT3:Float = profileNotes ? haxe.Timer.stamp() : 0;

				// Always maintain draw order; disabling note rendering must not leave stale positions.
				final sortOrder:Int = ClientPrefs.downScroll ? FlxSort.ASCENDING : FlxSort.DESCENDING;
				if (sortOrder != lastNoteSortOrder)
				{
					lastNoteSortOrder = sortOrder;
					noteSortDirty = true;
					noteSortFrame = 8;
				}

				// Sorting still touches the backing Flixel groups, including their
				// pooled slots, so base the adaptive interval on their actual sizes.
				final totalNotes:Int = notes.length + sustainNotes.length;
				final sortInterval:Int = ClientPrefs.adaptiveNoteSorting ? (totalNotes > 2000 ? 8 : (totalNotes > 400 ? 4 : 1)) : 1;
				#if LUA_ALLOWED
				if (luaArray.length > 0)
				{
					// Modcharts can change note positions between frames, so preserve
					// the existing periodic repair path whenever Lua scripts are loaded.
					noteSortFrame++;
					if (noteSortFrame >= sortInterval)
					{
						noteSortFrame = 0;
						if (noteLength > 0) bucketSortNotes(notes, sortOrder);
						if (sustainLength > 0) bucketSortNotes(sustainNotes, sortOrder);
						noteSortDirty = false;
					}
				}
				else
				#end
				if (noteSortDirty)
				{
					// Without scripts, note Y positions move uniformly with song time.
					// New/recycled notes are the only normal order-changing events.
					// Keep the old 1/4/8-frame batching, but do not count idle frames.
					noteSortFrame++;
					if (noteSortFrame >= sortInterval)
					{
						if (noteLength > 0) bucketSortNotes(notes, sortOrder);
						if (sustainLength > 0) bucketSortNotes(sustainNotes, sortOrder);
						noteSortDirty = false;
						noteSortFrame = 0;
					}
				}
			}
				final profT4:Float = profileNotes ? haxe.Timer.stamp() : 0;
				if (profileNotes)
				{
					profUpdate = (profT2 - profT1) * 1000;
					profSustain = (profT3 - profT2) * 1000;
					profSort = (profT4 - profT3) * 1000;
				}
			}

			destroyNotes();

			while(eventNotes.length > 0 && eventNotes[eventIndex] != null && Conductor.songPosition > eventNotes[eventIndex].strumTime) {
				var value1:String = '';
				if(eventNotes[eventIndex].value1 != null)
					value1 = eventNotes[eventIndex].value1;

				var value2:String = '';
				if(eventNotes[eventIndex].value2 != null)
					value2 = eventNotes[eventIndex].value2;

				triggerEventNote(eventNotes[eventIndex].event, value1, value2, eventNotes[eventIndex].strumTime);
				eventIndex++;
			}
		}

		#if debug
		if(!endingSong && !startingSong) {
			if (FlxG.keys.justPressed.ONE) {
				KillNotes();
				FlxG.sound.music.onComplete();
			}
			if(FlxG.keys.justPressed.TWO) { //Go 10 seconds into the future :O
				setSongTime(Conductor.songPosition + 10000);
				clearNotesBefore(Conductor.songPosition);
			}
			if(FlxG.keys.justPressed.THREE) { //Go 10 seconds back into the past :O
				setSongTime(Conductor.songPosition - 10000);
				clearNotesBefore(Conductor.songPosition);
			}
		}
		#end

		if ((trollingMode || SONG.song.toLowerCase() == 'anti-cheat-song') && startedCountdown && canPause && !endingSong) {
			if (FlxG.sound.music.length - Conductor.songPosition <= endingTimeLimit) {
				KillNotes(); //kill any existing notes
				FlxG.sound.music.time = 0;
				if (SONG.needsVoices) setVocalsTime(0);
				lastUpdateTime = 0.0;
				Conductor.songPosition = 0;
				notesAddedCount = eventIndex = 0;

				if (SONG.song.toLowerCase() != 'anti-cheat-song')
				{
						var noteIndex:Int = 0;
						while (unspawnNotes.length > 0 && unspawnNotes[noteIndex] != null)
						{
							unspawnNotes[noteIndex].wasHit = false;
							noteIndex++;
						}
				}
				if (canResync) resyncVocals();
				SONG.song.toLowerCase() != 'anti-cheat-song' ? loopSongLol() : loopCallback(0);
			}
		}

		if (ClientPrefs.showRendered)
		{
			renderedStatsTimer -= elapsed;
			if (renderedStatsTimer <= 0)
			{
				renderedStatsTimer = 0.25;
				if (!ffmpegMode) renderedTxt.text = 'FPS avg/1%/min: ${Math.round(perfAverageFps)}/${Math.round(perfOnePercentLowFps)}/${Math.round(perfMinimumFps)} | R/S: ${formatNumber(amountOfRenderedNotes)}/${formatNumber(skippedCount)}\nspawn ${Math.round(profSpawn * 10) / 10}ms (skip ${Math.round(profSkip * 10) / 10}ms) | notes ${Math.round(profUpdate * 10) / 10}ms | sustain ${Math.round(profSustain * 10) / 10}ms | sort ${Math.round(profSort * 10) / 10}ms | draw ${Math.round(profDraw * 10) / 10}ms';
				else renderedTxt.text = 'Rendered Notes: ${formatNumber(amountOfRenderedNotes)}/${formatNumber(maxRenderedNotes)}/${formatNumber(notes.members.length + sustainNotes.members.length)}';
			}
		}

		#if LUA_ALLOWED
		if (luaArray.length > 0)
		{
			setOnLuas('cameraX', camFollowPos.x);
			setOnLuas('cameraY', camFollowPos.y);
			setOnLuas('botPlay', cpuControlled);
			callOnLuas('onUpdatePost', [elapsed]);
		}
		#end

		if (shaderUpdates.length > 0)
			for (i in shaderUpdates){
				i(elapsed);
			}

		if (ffmpegMode)
		{
			if (!ClientPrefs.oldFFmpegMode) pipeFrame();
			else
			{
				var filename = CoolUtil.zeroFill(frameCaptured, 7);
				try {
					capture.save(renderPath + Paths.formatToSongPath(SONG.song) + #if !windows '/' #else '\\' #end, filename);
				}
				catch (e) //If it catches an error, try capturing the frame again. If it still catches an error, skip the frame
				{
					try {
						capture.save(renderPath + Paths.formatToSongPath(SONG.song) + #if !windows '/' #else '\\' #end, filename);
					}
					catch (e) {}
				}
			}
			if (ClientPrefs.renderGCRate > 0 && (frameCaptured / targetFPS) % ClientPrefs.renderGCRate == 0) System.gc();
			frameCaptured++;
		}
	}

	// Health icon updaters
	// This variable tracks the reset time for the Dave & Bambi/Strident Crisis icons.
	var iconSizeResetTime:Float = 0;
	private var iconP1HitboxCacheFrame:Dynamic = null;
	private var iconP2HitboxCacheFrame:Dynamic = null;
	private var iconP1HitboxCacheScale:Float = Math.NaN;
	private var iconP2HitboxCacheScale:Float = Math.NaN;
	public dynamic function updateIconsScale(elapsed:Float)
	{
		switch (ClientPrefs.iconBounceType) {
			case 'Old Psych':
				final oldPsychLerpAmount:Float = CoolUtil.boundTo(1 - (elapsed * 30 * playbackRate), 0, 1);
				iconP1.setGraphicSize(Std.int(FlxMath.lerp(iconP1.frameWidth, iconP1.width, oldPsychLerpAmount)),
					Std.int(FlxMath.lerp(iconP1.frameHeight, iconP1.height, oldPsychLerpAmount)));
				iconP2.setGraphicSize(Std.int(FlxMath.lerp(iconP2.frameWidth, iconP2.width, oldPsychLerpAmount)),
					Std.int(FlxMath.lerp(iconP2.frameHeight, iconP2.height, oldPsychLerpAmount)));

			case 'Strident Crisis':
				iconSizeResetTime = Math.max(0, iconSizeResetTime - elapsed);
				final iconLerp:Float = FlxEase.quartIn(iconSizeResetTime / 0.5);
				iconP1.setGraphicSize(Std.int(FlxMath.lerp(iconP1.frameWidth, iconP1.width, iconLerp)),
					Std.int(FlxMath.lerp(iconP1.frameHeight, iconP1.height, iconLerp)));
				iconP2.setGraphicSize(Std.int(FlxMath.lerp(iconP2.frameWidth, iconP2.width, iconLerp)),
					Std.int(FlxMath.lerp(iconP2.frameHeight, iconP2.height, iconLerp)));

			case 'Dave and Bambi':
				iconSizeResetTime = Math.max(0, iconSizeResetTime - elapsed / playbackRate);
				final iconLerp:Float = FlxEase.quartIn(iconSizeResetTime / 0.8);
				iconP1.setGraphicSize(Std.int(FlxMath.lerp(iconP1.frameWidth, iconP1.width, iconLerp)),
					Std.int(FlxMath.lerp(iconP1.frameHeight, iconP1.height, iconLerp)));
				iconP2.setGraphicSize(Std.int(FlxMath.lerp(iconP2.frameWidth, iconP2.width, iconLerp)),
					Std.int(FlxMath.lerp(iconP2.frameHeight, iconP2.height, iconLerp)));

			case 'Plank Engine':
				final funnyBeat = (Conductor.songPosition / 1000) * (Conductor.bpm / 60);
				final iconOffset:Float = Math.abs(Math.sin(funnyBeat * Math.PI)) * 16 - 4;
				iconP1.offset.y = iconOffset;
				iconP2.offset.y = iconOffset;

			case 'New Psych', 'VS Steve':
				final newPsychLerpAmount:Float = CoolUtil.boundTo(1 - (elapsed * 9 * playbackRate), 0, 1);
				final multP1:Float = FlxMath.lerp(1, iconP1.scale.x, newPsychLerpAmount);
				final multP2:Float = FlxMath.lerp(1, iconP2.scale.x, newPsychLerpAmount);
				final updateP1Hitbox:Bool = !ClientPrefs.skipUnchangedIconHitboxUpdates ||
					iconP1.scale.x != multP1 || iconP1.scale.y != multP1 ||
					iconP1HitboxCacheFrame != iconP1.frame || iconP1HitboxCacheScale != multP1;
				if (updateP1Hitbox)
				{
					iconP1.scale.set(multP1, multP1);
					iconP1.updateHitbox();
					iconP1HitboxCacheFrame = iconP1.frame;
					iconP1HitboxCacheScale = multP1;
				}
				final updateP2Hitbox:Bool = !ClientPrefs.skipUnchangedIconHitboxUpdates ||
					iconP2.scale.x != multP2 || iconP2.scale.y != multP2 ||
					iconP2HitboxCacheFrame != iconP2.frame || iconP2HitboxCacheScale != multP2;
				if (updateP2Hitbox)
				{
					iconP2.scale.set(multP2, multP2);
					iconP2.updateHitbox();
					iconP2HitboxCacheFrame = iconP2.frame;
					iconP2HitboxCacheScale = multP2;
				}
		}

		if (ClientPrefs.iconBounceType == 'Golden Apple') {
			iconP1.centerOffsets();
			iconP2.centerOffsets();
		}
	}

	var percent:Float = 0;
	var center:Float = 0;
	public dynamic function updateIconsPosition()
	{
		if (ClientPrefs.smoothHealth)
		{
			percent = 1 - (ClientPrefs.smoothHPBug ? (displayedHealth / maxHealth) : (FlxMath.bound(displayedHealth, 0, maxHealth) / maxHealth));

			final targetP1X:Float = 0 + healthBar.x + (healthBar.width * percent) + (150 * iconP1.scale.x - 150) / 2 - iconOffset;
			final targetP2X:Float = 0 + healthBar.x + (healthBar.width * percent) - (150 * iconP2.scale.x) / 2 - iconOffset * 2;
			if (!ClientPrefs.skipUnchangedIconPositionWrites || iconP1.x != targetP1X) iconP1.x = targetP1X;
			if (!ClientPrefs.skipUnchangedIconPositionWrites || iconP2.x != targetP2X) iconP2.x = targetP2X;
		}
		else //mb forgot to include this
		{
			center = healthBar.x + (healthBar.width * (FlxMath.remapToRange(healthBar.percent, 0, 100, 100, 0) * 0.01));
			final targetP1X:Float = center + (150 * iconP1.scale.x - 150) / 2 - iconOffset;
			final targetP2X:Float = center - (150 * iconP2.scale.x) / 2 - iconOffset * 2;
			if (!ClientPrefs.skipUnchangedIconPositionWrites || iconP1.x != targetP1X) iconP1.x = targetP1X;
			if (!ClientPrefs.skipUnchangedIconPositionWrites || iconP2.x != targetP2X) iconP2.x = targetP2X;
		}
	}

	function openPauseMenu()
	{
		persistentUpdate = false;
		persistentDraw = true;
		paused = true;

		if(FlxG.sound.music != null) {
			FlxG.sound.music.pause();
			pauseVocals();
		}
		openSubState(new PauseSubState());

		#if DISCORD_ALLOWED
		if(autoUpdateRPC) DiscordClient.changePresence(detailsPausedText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
		#end
	}

	function openChartEditor()
	{
		canResync = false;
		persistentUpdate = false;
		paused = true;
		if(FlxG.sound.music != null) FlxG.sound.music.stop();
		chartingMode = true;
		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Chart Editor", null, null, true);
		DiscordClient.resetClientID();
		#end
		FlxG.switchState(new ChartingState());
	}

	/**
	 * Return the first chart-note index whose strum time is greater than time.
	 * Chart notes are stably sorted after generation, so seeks can position the
	 * spawn cursor in O(log n) instead of scanning every unspawned note.
	 * Equal-time notes remain included, matching the previous <= loop exactly.
	 */
	private static function upperBoundChartNotes(notes:Array<PreloadedChartNote>, time:Float):Int
	{
		var low:Int = 0;
		var high:Int = notes.length;
		while (low < high)
		{
			final middle:Int = (low + high) >> 1;
			if (notes[middle].strumTime <= time)
				low = middle + 1;
			else
				high = middle;
		}
		return low;
	}

	/** Same upper-bound search for the event cursor; eventNotes are sorted too. */
	private static function upperBoundEventNotes(events:Array<EventNote>, time:Float):Int
	{
		var low:Int = 0;
		var high:Int = events.length;
		while (low < high)
		{
			final middle:Int = (low + high) >> 1;
			if (events[middle].strumTime <= time)
				low = middle + 1;
			else
				high = middle;
		}
		return low;
	}

	public function loopCallback(startingPoint:Float = 0)
	{
		KillNotes(); //kill any existing notes
		FlxG.sound.music.time = startingPoint;
		if (SONG.needsVoices) setVocalsTime(startingPoint);
		lastUpdateTime = startingPoint;
		Conductor.songPosition = startingPoint;
		// Threadripper-inspired upper-bound cursors: seek directly to the first
		// future note/event instead of walking every earlier chart entry.
		// The <= boundary is preserved, including all simultaneous notes/events.
		notesAddedCount = upperBoundChartNotes(unspawnNotes, startingPoint);
		eventIndex = upperBoundEventNotes(eventNotes, startingPoint);

		if (!ClientPrefs.showNotes)
		{
			var noteIndex:Int = 0;
			while (unspawnNotes.length > 0 && unspawnNotes[noteIndex] != null)
			{
				unspawnNotes[noteIndex].wasHit = false;
				noteIndex++;
			}
		}
	}

	public var isDead:Bool = false; //Don't mess with this on Lua!!!
	public var gameOverTimer:FlxTimer;
	function doDeathCheck(?skipHealthCheck:Bool = false) {
		if ((skipHealthCheck || health <= 0) && !practiceMode && !isDead)
		{
			final ret:Dynamic = callOnLuas('onGameOver', [], false);
			stagesFunc(function(stage:BaseStage) stage.onGameOver());
			if(ret != FunkinLua.Function_Stop) {
				boyfriend.stunned = true;
				deathCounter++;

				canResync = false;
				paused = true;

				vocals.stop();
				opponentVocals.stop();
				FlxG.sound.music.stop();

				persistentUpdate = false;
				persistentDraw = false;
				FlxTimer.globalManager.clear();
				FlxTween.globalManager.clear();
				#if LUA_ALLOWED
				modchartTimers.clear();
				modchartTweens.clear();
				#end
				FlxG.camera.filters = [];

				if(GameOverSubstate.deathDelay > 0)
				{
					gameOverTimer = new FlxTimer().start(GameOverSubstate.deathDelay, function(_)
					{
						vocals.stop();
						opponentVocals.stop();
						FlxG.sound.music.stop();
						openSubState(new GameOverSubstate(boyfriend, PlayState.instance));
						gameOverTimer = null;
					});
				}
				else
				{
					vocals.stop();
					opponentVocals.stop();
					FlxG.sound.music.stop();
					openSubState(new GameOverSubstate(boyfriend, PlayState.instance));
				}

				#if DISCORD_ALLOWED
				// Game Over doesn't get his its variable because it's only used here
				if(autoUpdateRPC) DiscordClient.changePresence("Game Over - " + detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
				#end
				isDead = true;
				return true;
			}
		}
		return false;
	}

	public function getControl(key:String) {
		var pressed:Bool = Reflect.getProperty(controls, key);
		//trace('Control result: ' + pressed);
		return pressed;
	}

	public function triggerEventNote(eventName:String, value1:String, value2:String, strumTime:Float) {
		var flValue1:Null<Float> = Std.parseFloat(value1);
		var flValue2:Null<Float> = Std.parseFloat(value2);
		if(Math.isNaN(flValue1)) flValue1 = null;
		if(Math.isNaN(flValue2)) flValue2 = null;

		switch(eventName) {
			case 'Hey!':
				if (ClientPrefs.charsAndBG) {
					var value:Int = 2;
					switch(value1.toLowerCase().trim()) {
						case 'bf' | 'boyfriend' | '0':
							value = 0;
						case 'gf' | 'girlfriend' | '1':
							value = 1;
					}

					var time:Float = Std.parseFloat(value2);
					if(Math.isNaN(time) || time <= 0) time = 0.6;

					if(value != 0) {
						if(dad.curCharacter.startsWith('gf')) { //Tutorial GF is actually Dad! The GF is an imposter!! ding ding ding ding ding ding ding, dindinding, end my suffering
							dad.playAnim('cheer', true);
							dad.specialAnim = true;
							dad.heyTimer = time;
						} else if (gf != null) {
							gf.playAnim('cheer', true);
							gf.specialAnim = true;
							gf.heyTimer = time;
						}
					}
					if(value != 1) {
						boyfriend.playAnim('hey', true);
						boyfriend.specialAnim = true;
						boyfriend.heyTimer = time;
					}
				}

			case 'Set GF Speed':
				var value:Int = Std.parseInt(value1);
				if(Math.isNaN(value) || value < 1) value = 1;
				gfSpeed = value;
				if (Conductor.bpm >= 500) singDurMult = value;

			case 'Enable Camera Bop':
				camZooming = true;

			case 'Disable Camera Bop':
				camZooming = false;
				FlxG.camera.zoom = defaultCamZoom;
				camHUD.zoom = 1;

			case 'Enable Bot Energy':
				if (!cpuControlled)
				{
					canUseBotEnergy = true;
					energyBarBG.visible = energyBar.visible = energyTxt.visible = true;
					var varsFadeIn:Array<Dynamic> = [energyBarBG, energyBar, energyTxt];
					for (i in 0...varsFadeIn.length) FlxTween.tween(varsFadeIn[i], {alpha: 1}, 0.75, {ease: FlxEase.expoOut});
				}

			case 'Disable Bot Energy':
				if (!cpuControlled)
				{
					canUseBotEnergy = false;
					if (usingBotEnergy) usingBotEnergy = false;
					var varsFadeIn:Array<Dynamic> = [energyBarBG, energyBar, energyTxt];
					for (i in 0...varsFadeIn.length)
						FlxTween.tween(varsFadeIn[i], {alpha: 0}, 0.75, {ease: FlxEase.expoOut, onComplete: function(_)
						{
							varsFadeIn[i].visible = false;
						}});
				}

			case 'Set Bot Energy Speeds':
				var drainSpeed:Float = Std.parseFloat(value1);
				if (Math.isNaN(drainSpeed)) drainSpeed = 1;
				energyDrainSpeed = drainSpeed;

				var refillSpeed:Float = Std.parseFloat(value2);
				if (Math.isNaN(refillSpeed)) refillSpeed = 1;
				energyRefillSpeed = refillSpeed;

			case 'Credits Popup':
			{
				var string1:String = (value1.length > 1 ? value1 : SONG.song);
				var string2:String = (value2.length > 1 ? value2 : SONG.songCredit);

				var creditsPopup:CreditsPopUp = new CreditsPopUp(FlxG.width, 200, string1, string2);
				creditsPopup.camera = camHUD;
				creditsPopup.scrollFactor.set();
				creditsPopup.x = creditsPopup.width * -1;
				add(creditsPopup);

				FlxTween.tween(creditsPopup, {x: 0}, 0.5, {ease: FlxEase.backOut, onComplete: function(tweeen:FlxTween)
				{
					FlxTween.tween(creditsPopup, {x: creditsPopup.width * -1} , 1, {ease: FlxEase.backIn, onComplete: function(tween:FlxTween)
					{
						creditsPopup.destroy();
					}, startDelay: 3});
				}});
			}
			case 'Camera Bopping':
				var _interval:Int = Std.parseInt(value1);
				if (Math.isNaN(_interval))
					_interval = 4;
				var _intensity:Float = Std.parseFloat(value2);
				if (Math.isNaN(_intensity))
					_intensity = 1;

				camBopIntensity = _intensity;
				camBopInterval = _interval;
				if (_interval != 4) usingBopIntervalEvent = true;
					else usingBopIntervalEvent = false;

			case 'Tween Camera Zoom':
				var zoom:Float = ogCamZoom;

				if (value1 != 'default' && value1.trim() != '') {
				  var parsedZoom:Float = Std.parseFloat(value1);
				  if (!Math.isNaN(parsedZoom)) {
					zoom = parsedZoom;
				  }
				}

				var split:Array<String> = value2.split(',');
				var duration:Float = 0;
				var ease:Dynamic = FlxEase.linear;

				if (split.length > 0 && split[0].trim() != '') {
				  var parsedDuration:Float = Std.parseFloat(split[0].trim());
				  if (!Math.isNaN(parsedDuration)) {
					duration = parsedDuration / playbackRate;
				  }
				}
				if (split.length > 1) ease = psychlua.LuaUtils.getFlxEaseByString(split[1]);

				cameraTwn?.cancel();
				if (camZooming) {
				  cameraTwn = FlxTween.tween(this, {_defaultCamZoom: zoom}, duration, {ease: ease, onComplete:
					function (twn:FlxTween) {
					  cameraTwn = null;
					}
				  });
				} else {
				  _defaultCamZoom = zoom;
				  cameraTwn = FlxTween.tween(FlxG.camera, {zoom: zoom}, duration, {ease: ease, onComplete:
					function (twn:FlxTween) {
					  cameraTwn = null;
					}
				  });
				}

			case 'Camera Twist':
				camTwist = true;
				var _intensity:Float = Std.parseFloat(value1);
				if (Math.isNaN(_intensity))
					_intensity = 0;
				var _intensity2:Float = Std.parseFloat(value2);
				if (Math.isNaN(_intensity2))
					_intensity2 = 0;
				camTwistIntensity = _intensity;
				camTwistIntensity2 = _intensity2;
				if (_intensity2 == 0)
				{
					camTwist = false;
					for (i in [camHUD, camGame])
					{
						FlxTween.cancelTweensOf(i);
						FlxTween.tween(i, {angle: 0, x: 0, y: 0}, 1, {ease: FlxEase.sineOut});
					}
				}
			case 'Change Note Multiplier':
				var noteMultiplier:Float = Std.parseFloat(value1);
				if (Math.isNaN(noteMultiplier))
					noteMultiplier = 1;

				if (value2 == "") {
					polyphonyOppo = noteMultiplier;
					polyphonyBF = noteMultiplier;
				} else {
					switch(value2) {
						case "1": polyphonyOppo = noteMultiplier;
						case "2": polyphonyBF = noteMultiplier;
					}
				}

			case 'Set Camera Zoom', 'Set Cam Zoom': //Set Cam Zoom was added just to make it cross-compatible with the mod i use that has this specific event
				var newZoom:Float = ogCamZoom;
				if (value1 != 'default' && value1.trim() != '') {
				  var parsedZoom:Float = Std.parseFloat(value1);
				  if (!Math.isNaN(parsedZoom)) {
					newZoom = parsedZoom;
				  }
				}

				defaultCamZoom = newZoom;

			case 'Fake Song Length':
				var fakelength:Float = Std.parseFloat(value1);
				fakelength *= (Math.isNaN(fakelength) ? 1 : 1000); //don't multiply if value1 is null, but do if value1 is not null
				var doTween:Bool = value2 == "true" ? true : false;
				if (Math.isNaN(fakelength))
					fakelength = FlxG.sound.music.length;
				if (doTween = true) FlxTween.tween(this, {songLength: fakelength}, 1, {ease: FlxEase.expoOut});
				if (doTween = true && (Math.isNaN(fakelength))) FlxTween.tween(this, {songLength: FlxG.sound.music.length}, 1, {ease: FlxEase.expoOut});
				songLength = fakelength;

			case 'Add Camera Zoom':
				if(ClientPrefs.camZooms && camHUD.zoom < 1.35) {
					var camZoom:Float = Std.parseFloat(value1);
					var hudZoom:Float = Std.parseFloat(value2);
					if(Math.isNaN(camZoom)) camZoom = 0.015;
					if(Math.isNaN(hudZoom)) hudZoom = 0.03;

					camBopFactor += camZoom;
					camHUD.zoom += hudZoom;
				}

			case 'Play Animation':
				//trace('Anim to play: ' + value1);
				var char:Character = dad;
				switch(value2.toLowerCase().trim()) {
					case 'bf' | 'boyfriend':
						char = boyfriend;
					case 'gf' | 'girlfriend':
						char = gf;
					default:
						var val2:Int = Std.parseInt(value2);
						if(Math.isNaN(val2)) val2 = 0;

						switch(val2) {
							case 1: char = boyfriend;
							case 2: char = gf;
						}
				}

				if (char != null && ClientPrefs.charsAndBG)
				{
					char.playAnim(value1, true);
					char.specialAnim = true;
				}

			// Evil
			case 'Windows Notification':
				if (value1 == "") value1 = "JS Engine";
				if (value2 == "") value2 = "Are you doing that one bambi song?";
				sendWindowsNotification(value1, value2, true);

			case 'Camera Follow Pos':
				if(camFollow != null)
				{
					var val1:Float = Std.parseFloat(value1);
					var val2:Float = Std.parseFloat(value2);
					if(Math.isNaN(val1)) val1 = 0;
					if(Math.isNaN(val2)) val2 = 0;

					isCameraOnForcedPos = false;
					if(!Math.isNaN(Std.parseFloat(value1)) || !Math.isNaN(Std.parseFloat(value2))) {
						camFollow.x = val1;
						camFollow.y = val2;
						isCameraOnForcedPos = true;
					}
				}

			case 'Alt Idle Animation':
				var char:Character = dad;
				switch(value1.toLowerCase().trim()) {
					case 'gf' | 'girlfriend':
						char = gf;
					case 'boyfriend' | 'bf':
						char = boyfriend;
					default:
						var val:Int = Std.parseInt(value1);
						if(Math.isNaN(val)) val = 0;

						switch(val) {
							case 1: char = boyfriend;
							case 2: char = gf;
						}
				}

				if (char != null)
				{
					char.idleSuffix = value2;
					char.recalculateDanceIdle();
				}

			case 'Screen Shake':
				var valuesArray:Array<String> = [value1, value2];
				var targetsArray:Array<FlxCamera> = [camGame, camHUD];
				for (i in 0...targetsArray.length) {
					var split:Array<String> = valuesArray[i].split(',');
					var duration:Float = 0;
					var intensity:Float = 0;
					if(split[0] != null) duration = Std.parseFloat(split[0].trim());
					if(split[1] != null) intensity = Std.parseFloat(split[1].trim());
					if(Math.isNaN(duration)) duration = 0;
					if(Math.isNaN(intensity)) intensity = 0;

					if(duration > 0 && intensity != 0) {
						targetsArray[i].shake(intensity, duration);
					}
				}


			case 'Change Character':
			if (ClientPrefs.charsAndBG)
			{
				var charType:Int = 0;
				switch(value1.toLowerCase().trim()) {
					case 'gf' | 'girlfriend':
						charType = 2;
					case 'dad' | 'opponent':
						charType = 1;
					default:
						charType = Std.parseInt(value1);
						if(Math.isNaN(charType)) charType = 0;
				}

				switch(charType) {
					case 0:
						if(boyfriend.curCharacter != value2) {
							if(!boyfriendMap.exists(value2)) {
								addCharacterToList(value2, charType);
							}

							var lastAlpha:Float = boyfriend.alpha;
							boyfriend.alpha = 0.00001;
							boyfriend = boyfriendMap.get(value2);
							boyfriend.alpha = lastAlpha;
							if (!value2.startsWith('bf') && !value2.startsWith('boyfriend')) iconP1.changeIcon(boyfriend.healthIcon);
							else {
								final iconToChange:String = switch (ClientPrefs.bfIconStyle){
									case 'VS Nonsense V2': 'bfnonsense';
									case 'Doki Doki+': 'bfdoki';
									case 'Leather Engine': 'bfleather';
									case "Mic'd Up": 'bfmup';
									case "FPS Plus": 'bffps';
									case "OS 'Engine'": 'bfos';
									default: 'bf';
								}
								if (iconToChange != 'bf')
									iconP1.changeIcon(iconToChange);
							}
							if (boyfriend.noteskin != null) bfNoteskin = boyfriend.noteskin;
						}
						setOnLuas('boyfriendName', boyfriend.curCharacter);

					case 1:
						if(dad.curCharacter != value2) {
							if(!dadMap.exists(value2)) {
								addCharacterToList(value2, charType);
							}

							var wasGf:Bool = dad.curCharacter.startsWith('gf');
							var lastAlpha:Float = dad.alpha;
							dad.alpha = 0.00001;
							dad = dadMap.get(value2);
							if(!dad.curCharacter.startsWith('gf')) {
								if(wasGf && gf != null) {
									gf.visible = true;
								}
							} else if(gf != null) {
								gf.visible = false;
							}
							dad.alpha = lastAlpha;
							iconP2.changeIcon(dad.healthIcon);
							if (ClientPrefs.botTxtStyle == 'VS Impostor') {
								if (botplayTxt != null) FlxTween.color(botplayTxt, 1, botplayTxt.color, FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]));

								if (scoreTxt != null && !ClientPrefs.hideHud) FlxTween.color(scoreTxt, 1, scoreTxt.color, FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]));
							}
							if (ClientPrefs.scoreStyle == 'JS Engine' && !ClientPrefs.hideHud)
								if (scoreTxt != null) FlxTween.color(scoreTxt, 1, scoreTxt.color, FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]));

							if (dad.noteskin != null) dadNoteskin = dad.noteskin;
						}
						setOnLuas('dadName', dad.curCharacter);

					case 2:
						if(gf != null)
						{
							if(gf.curCharacter != value2)
							{
								if(!gfMap.exists(value2))
								{
									addCharacterToList(value2, charType);
								}

								var lastAlpha:Float = gf.alpha;
								gf.alpha = 0.00001;
								gf = gfMap.get(value2);
								gf.alpha = lastAlpha;
							}
							setOnLuas('gfName', gf.curCharacter);
						}
				}
				shouldDrainHealth = (opponentDrain || (opponentChart ? boyfriend.healthDrain : dad.healthDrain));
				if (!opponentDrain && !Math.isNaN((opponentChart ? boyfriend : dad).drainAmount)) healthDrainAmount = opponentChart ? boyfriend.drainAmount : dad.drainAmount;
				if (!opponentDrain && !Math.isNaN((opponentChart ? boyfriend : dad).drainFloor)) healthDrainFloor = opponentChart ? boyfriend.drainFloor : dad.drainFloor;
				reloadHealthBarColors(dad.healthColorArray, boyfriend.healthColorArray);
				if (ClientPrefs.showNotes)
				{
					for (i in strumLineNotes.members)
					{
						var noteskin:String = (i.player == 0 ? dadNoteskin : bfNoteskin);
						if (noteskin != null)
						{
							i.updateNoteSkin(noteskin);
							i.useRGBShader = noteskin.length < 1 && ClientPrefs.enableColorShader;
						}
					}
				}
				if (ClientPrefs.noteColorStyle == 'Char-Based')
				{
					for (group in [notes, sustainNotes])
						for (note in group){
							if (note == null || !note.alive)
								continue;
							if (ClientPrefs.enableColorShader) note.updateRGBColors();
						}
				}
			}

			case 'Rainbow Eyesore':
				#if SHADERS_ALLOWED
				final val2:Float = (Std.parseFloat(value2) <= 0 || Math.isNaN(Std.parseFloat(value2))) ? 1 : Std.parseFloat(value2);

				if(ClientPrefs.flashing && ClientPrefs.shaders && curStep < Std.parseInt(value1)) {
					disableTheTripper = false;
					disableTheTripperAt = Std.parseInt(value1);
					FlxG.camera.addShader(screenshader.shader);
					screenshader.waveAmplitude = 1;
					screenshader.waveFrequency = 2;
					screenshader.waveSpeed = val2 * playbackRate;
					screenshader.shader.time = new flixel.math.FlxRandom().float(-1e3, 1e3);
					screenshader.enabled = true;
				}
				#end
			case 'Popup':
				final title:String = (value1);
				final message:String = (value2);
				FlxG.sound.music.pause();
				pauseVocals();

				lime.app.Application.current.window.alert(message, title);
				FlxG.sound.music.resume();
				unpauseVocals();
			case 'Popup (No Pause)':
				final title:String = (value1);
				final message:String = (value2);

				lime.app.Application.current.window.alert(message, title);

			case 'Change Scroll Speed':
				if (songSpeedType == "constant")
					return;
				var val1:Float = Std.parseFloat(value1);
				var val2:Float = Std.parseFloat(value2);
				if(Math.isNaN(val1)) val1 = 1;
				if(Math.isNaN(val2)) val2 = 0;

				var newValue:Float = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed', 1) * val1;

				if(val2 <= 0)
				{
					songSpeed = newValue;
				}
				else
				{
					songSpeedTween = FlxTween.tween(this, {songSpeed: newValue}, val2 / playbackRate, {ease: FlxEase.linear, onComplete:
						function (twn:FlxTween)
						{
							songSpeedTween = null;
						}
					});
				}

			case 'Change Song Name':
				if(ClientPrefs.timeBarType == 'Song Name')
				{
					if (value1.length > 1)
						timeTxt.text = value1;
					else timeTxt.text = curSong;
				}

			case 'Set Property':
				try
				{
					var split:Array<String> = value1.split('.');
					if(split.length > 1) {
						FunkinLua.setVarInArray(FunkinLua.getPropertyLoopThingWhatever(split), split[split.length-1], value2);
					} else {
						FunkinLua.setVarInArray(this, value1, value2);
					}
				}
				catch(e:Dynamic)
				{
					var len:Int = e.message.indexOf('\n') + 1;
					if(len <= 0) len = e.message.length;
					#if LUA_ALLOWED
					addTextToDebug('ERROR ("Set Property" Event) - ' + e.message.substr(0, len), FlxColor.RED);
					#else
					FlxG.log.warn('ERROR ("Set Property" Event) - ' + e.message.substr(0, len));
					#end
				}
		}
		stagesFunc(function(stage:BaseStage) stage.eventCalled(eventName, value1, value2, flValue1, flValue2, strumTime));
		callOnLuas('onEvent', [eventName, value1, value2, strumTime]);
	}

	function sendWindowsNotification(title:String, desc:String, isEvent:Bool = false) {
		// haha i got them from slushi engine :) (by nael2xd)
		#if (cpp && windows)
		if (PlatformUtil.detectWine() == true){
			trace("Wine detected!");
			return;
		}
		#end
		#if windows
		function getWindowsVersion() {
			var windowsVersions:Map<String, Int> = [
				"Windows 11" => 11,
				"Windows 10" => 10,
				"Windows 8.1" => 8,
				"Windows 8" => 8,
				"Windows 7" => 7,
			];

			var platformLabel = lime.system.System.platformLabel;
			var words = platformLabel.split(" ");
			var windowsIndex = words.indexOf("Windows");
			var result = "";
			if (windowsIndex != -1 && windowsIndex < words.length - 1)
			{
				result = words[windowsIndex] + " " + words[windowsIndex + 1];
			}

			if (windowsVersions.exists(result)) return windowsVersions.get(result);

			return 0;
		}

		var powershellCommand = "powershell -Command \"& {$ErrorActionPreference = 'Stop';"
		+ "$title = '"
		+ desc
		+ "';"
		+ "[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] > $null;"
		+ "$template = [Windows.UI.Notifications.ToastNotificationManager]::GetTemplateContent([Windows.UI.Notifications.ToastTemplateType]::ToastText01);"
		+ "$toastXml = [xml] $template.GetXml();"
		+ "$toastXml.GetElementsByTagName('text').AppendChild($toastXml.CreateTextNode($title)) > $null;"
		+ "$xml = New-Object Windows.Data.Xml.Dom.XmlDocument;"
		+ "$xml.LoadXml($toastXml.OuterXml);"
		+ "$toast = [Windows.UI.Notifications.ToastNotification]::new($xml);"
		+ "$toast.Tag = 'Test1';"
		+ "$toast.Group = 'Test2';"
		+ "$notifier = [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier('"
		+ title
		+ "');"
		+ "$notifier.Show($toast);}\"";

		if (title != null && title != "" && desc != null && desc != "" && getWindowsVersion() != 7)
			new HiddenProcess(powershellCommand);

		#else
		if (isEvent) {
			#if linux
			addTextToDebug('Windows Notifications are not currently supported on Linux!', FlxColor.RED);
			return;
			#else
			trace('Windows Notifications are not currently supported on this platform!');
			return;
			#end
		}
		#end
	}

	public function moveCameraSection():Void {
		if(SONG.notes[curSection] == null) return;

		if (gf != null && SONG.notes[curSection].gfSection)
		{
			moveCamera('gf');
			callOnLuas('onMoveCamera', ['gf']);
			return;
		}

		if (!SONG.notes[curSection].mustHitSection)
		{
			moveCamera('dad');
			callOnLuas('onMoveCamera', ['dad']);
		}
		else
		{
			moveCamera('bf');
			callOnLuas('onMoveCamera', ['boyfriend']);
		}
	}

	var cameraTwn:FlxTween;
	public function moveCamera(focus:String = "bf")
	{
		var char:Character = null;
		var charCamOffset:Array<Float> = [0, 0];
		switch (focus)
		{
			case 'gf' if (gf != null):
				char = gf;
				charCamOffset = girlfriendCameraOffset;

			case 'dad' if (dad != null):
				char = dad;
				charCamOffset = opponentCameraOffset;

			case 'bf' if (boyfriend != null):
				char = boyfriend;
				charCamOffset = boyfriendCameraOffset;

			default:
				return;
		}
		if (char != null) {
			final mid = char.getMidpoint();
			camFollow.set(
				mid.x - (char == gf ? 0 : char == boyfriend ? 100 : -150),
				mid.y - (char == gf ? 0 : 100)
			);
			camFollow.x += (char == boyfriend ? -1 : 1) * char.cameraPosition[0] + charCamOffset[0];
			camFollow.y += char.cameraPosition[1] + charCamOffset[1];
		}
	}

	function snapCamFollowToPos(x:Float, y:Float) {
		camFollow.set(x, y);
		camFollowPos.setPosition(x, y);
	}

	public function unpauseVocals()
	{
		for (i in [vocals, opponentVocals])
			if (i != null && i.time <= FlxG.sound.music.length)
				i.resume();
	}
	public function pauseVocals()
	{
		for (i in [vocals, opponentVocals])
			if (i != null && i.time <= FlxG.sound.music.length)
				i.pause();
	}
	public function setVocalsTime(time:Float)
	{
		for (i in [vocals, opponentVocals])
			if (i != null && i.time < vocals.length)
				i.time = time;
	}

	public function finishSong(?ignoreNoteOffset:Bool = false):Void
	{
		if (!trollingMode && SONG.song.toLowerCase() != 'anti-cheat-song') {
			updateTime = false;
			FlxG.sound.music.volume = 0;
			vocals.volume = opponentVocals.volume = 0;
			FlxG.mouse.unload(); // just in case you changed it beforehand
			pauseVocals();
			if(!ffmpegMode){
				if(ClientPrefs.noteOffset <= 0 || ignoreNoteOffset) {
					endCallback();
				} else {
					finishTimer = new FlxTimer().start(ClientPrefs.noteOffset / 1000, function(tmr:FlxTimer) {
						endCallback();
					});
				}
			} else endCallback();
		}
	}

	public function loopSongLol()
	{
		stepsToDo = /* You need stepsToDo to change, otherwise the sections break. */ curStep = curBeat = curSection = 0; // Wow.
		oldStep  = -1;

		// And now it's time for the actual troll mode stuff
		var TROLL_MAX_SPEED:Float = 2048; // Default is medium max speed
		switch(ClientPrefs.trollMaxSpeed) {
			case 'Lowest':
				TROLL_MAX_SPEED = 256;
			case 'Lower':
				TROLL_MAX_SPEED = 512;
			case 'Low':
				TROLL_MAX_SPEED = 1024;
			case 'Medium':
				TROLL_MAX_SPEED = 2048;
			case 'High':
				TROLL_MAX_SPEED = 5120;
			case 'Highest':
				TROLL_MAX_SPEED = 10000;
			default:
				TROLL_MAX_SPEED = 1.79e+308; //no limit (until you eventually suffer the fate of crashing :trollface:)
		}

		if (ClientPrefs.voiidTrollMode) {
			playbackRate *= 1.05;
		} else {
			playbackRate += calculateTrollModeStuff(playbackRate);
		}

		if (playbackRate >= TROLL_MAX_SPEED && ClientPrefs.trollMaxSpeed != 'Disabled') { // Limit playback rate to the troll mode max speed
			playbackRate = TROLL_MAX_SPEED;
		}
	}

	function calculateTrollModeStuff(pb:Float):Float {
		// Peak Code 2
		if (pb >= 2 && pb < 4) return 0.1;
		if (pb >= 4 && pb < 8) return 0.2;
		if (pb >= 8 && pb < 16) return 0.4;
		if (pb >= 16 && pb < 32) return 0.8;
		if (pb >= 32 && pb < 64) return 1.6;
		if (pb >= 64 && pb < 128) return 3.2;
		if (pb >= 128 && pb < 256) return 6.4;
		if (pb >= 256 && pb < 512) return 12.8;
		if (pb >= 512) return 25.6;
		return 0.05;
	}

	function calculateResetTime():Float {
		if (ClientPrefs.strumLitStyle == 'BPM Based') return (Conductor.stepCrochet * 1.5 / 1000) / playbackRate;
		return 0.15 / playbackRate;
	}

	public var transitioning = false;
	public function endSong():Void
	{
		timeBarBG.visible = false;
		timeBar.visible = false;
		timeTxt.visible = false;
		canPause = false;
		endingSong = true;
		camZooming = false;
		inCutscene = false;
		updateTime = false;

		startedCountdown = false;

		deathCounter = 0;
		seenCutscene = false;

		#if ACHIEVEMENTS_ALLOWED
		var weekNoMiss:String = WeekData.getWeekFileName() + '_nomiss';
		checkForAchievement([weekNoMiss, 'ur_bad', 'ur_good', 'hype', 'two_keys', 'toastie', 'debugger']);
		#end

		final ret:Dynamic = callOnLuas('onEndSong', [], true);
		if(ret != FunkinLua.Function_Stop && !transitioning) {
			if (!cpuControlled && !playerIsCheating && ClientPrefs.safeFrames <= 10)
			{
				var percent:Float = ratingPercent;
				if(Math.isNaN(percent)) percent = 0;
				Highscore.saveScore(SONG.song, Std.int(songScore), storyDifficulty, percent);
			}
			playbackRate = 1;

			if (chartingMode)
			{
				if (!ffmpegMode) openChartEditor();
				else
				{
					endingTime = haxe.Timer.stamp();
					FlxG.switchState(new RenderingDoneSubState(endingTime - startingTime));
					chartingMode = true;
				}
				return;
			}

			if (isStoryMode && !wasOriginallyFreeplay)
			{
				campaignScore += songScore;
				campaignMisses += Std.int(songMisses);

				storyPlaylist.remove(storyPlaylist[0]);

				if (storyPlaylist.length <= 0)
				{
					Mods.loadTopMod();
					Paths.playMenuMusic(true);
					#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

					canResync = false;
					FlxG.switchState(new StoryMenuState());

					if(!ClientPrefs.getGameplaySetting('practice', false) && !ClientPrefs.getGameplaySetting('botplay', false)) {
						StoryMenuState.weekCompleted.set(WeekData.weeksList[storyWeek], true);

						Highscore.saveWeekScore(WeekData.getWeekFileName(), Std.int(campaignScore), storyDifficulty);

						FlxG.save.data.weekCompleted = StoryMenuState.weekCompleted;
						FlxG.save.flush();
					}
					changedDifficulty = false;
					
					playerIsCheating = false;
				}
				else
				{
					var difficulty:String = CoolUtil.getDifficultyFilePath();

					trace('LOADING NEXT SONG');
					trace(Paths.formatToSongPath(PlayState.storyPlaylist[0]) + difficulty);

					FlxTransitionableState.skipNextTransIn = true;
					FlxTransitionableState.skipNextTransOut = true;

					prevCamFollow = camFollow;
					prevCamFollowPos = camFollowPos;

					PlayState.SONG = Song.loadFromJson(PlayState.storyPlaylist[0] + difficulty, PlayState.storyPlaylist[0]);

					canResync = false;
					FlxG.sound.music.stop();
					LoadingState.loadAndSwitchState(new PlayState());
				}
			}
			else
			{
				trace('WENT BACK TO FREEPLAY??');
				Mods.loadTopMod();
				#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

				canResync = false;
				if (!ffmpegMode) FlxG.switchState(new FreeplayState());
				else
				{
					endingTime = haxe.Timer.stamp();
					FlxG.switchState(new RenderingDoneSubState(endingTime - startingTime));
				}
				Paths.playMenuMusic(true);
				changedDifficulty = false;
				
				playerIsCheating = false;
			}
			transitioning = true;
		}
	}

	public function KillNotes() {
		// All currently spawned notes are removed below.
		limitNC = 0;
		for (note in activeChartNotes) if (note != null) note.activeListIndex = -1;
		for (note in activeSustainChartNotes) if (note != null) note.activeListIndex = -1;
		activeChartNotes.resize(0);
		activeSustainChartNotes.resize(0);
		activeChartTombstones = 0;
		activeSustainChartTombstones = 0;
		if (notes != null)
		{
			for (note in notes.members)
			{
				if (note == null) continue;
				note.countsTowardLimit = false;
				note.inNoteGroup = false;
				note.inFreeNotePool = false;
				note.activeListIndex = -1;
				note.kill();
			}
			// remove(note, true) searches and shifts the array for every member.
			// One clear pass makes large seek/restart cleanups linear instead.
			notes.clear();
		}
		if (sustainNotes != null)
		{
			for (note in sustainNotes.members)
			{
				if (note == null) continue;
				note.countsTowardLimit = false;
				note.inNoteGroup = false;
				note.inFreeNotePool = false;
				note.activeListIndex = -1;
				note.kill();
			}
			sustainNotes.clear();
		}
		#if mobile
		if (notes != null) (cast notes:mobile.MobileNoteRenderGroup).rebuildRenderMembers(activeChartNotes);
		if (sustainNotes != null) (cast sustainNotes:mobile.MobileNoteRenderGroup).rebuildRenderMembers(activeSustainChartNotes);
		#end
		// Notes removed by a seek/loop are no longer group members. Drop their
		// old pool entries; queued kills can safely repopulate the lists later.
		freeNotes.resize(0);
		freeSustainNotes.resize(0);
		//unspawnNotes = [];
		//eventNotes = [];
	}

	public function restartSong(noTrans:Bool = true)
	{
		PlayState.instance.paused = true; // For lua
		FlxG.sound.music.volume = 0;
		vocals.volume = opponentVocals.volume = 0;

		FlxTransitionableState.skipNextTransOut = noTrans;
		FlxG.resetState();
	}

	public var totalPlayed:Int = 0;
	public var totalNotesHit:Float = 0.0;
	public var totalNotes:Float = 0;
	public var showComboNum:Bool = true;
	public var showRating:Bool = true;

	// Stores Ratings and Combo Sprites in a group
	public var popUpGroup:FlxTypedSpriteGroup<Popup>;

	private function cachePopUpScore()
	{
		if (isPixelStage)
		{
			pixelShitPart1 = 'pixelUI/';
			pixelShitPart2 = '-pixel';
		}

		var normalRating:String = 'ratings/' + ClientPrefs.ratingType.toLowerCase().replace(' ', '-').trim() + '/';

		pixelShitPart1 += normalRating;

		Paths.image(pixelShitPart1 + "perfect" + pixelShitPart2);
		Paths.image(pixelShitPart1 + "sick" + pixelShitPart2);
		Paths.image(pixelShitPart1 + "good" + pixelShitPart2);
		Paths.image(pixelShitPart1 + "bad" + pixelShitPart2);
		Paths.image(pixelShitPart1 + "shit" + pixelShitPart2);
		Paths.image(pixelShitPart1 + "miss" + pixelShitPart2);

		for (i in 0...10) Paths.image(pixelShitPart1 + 'num' + i + pixelShitPart2);
		if (Paths.fileExists('images/${normalRating}' + 'hitStrings.txt', TEXT))
			hitStrings = Mods.mergeAllTextsNamed('images/${normalRating}' + 'hitStrings.txt', null, false);

		if (Paths.fileExists('images/${normalRating}' + 'fcStrings.txt', TEXT))
			fcStrings = Mods.mergeAllTextsNamed('images/${normalRating}' + 'fcStrings.txt', null, false);
	}

	var rating:Popup = null;
	var numScore:Popup = null;
	var daRating:Rating = null;
	var noteDiff = 0.0;

	function judgeNote(note:Note = null, ?miss:Bool = false)
	{
		if (note == null || !note.alive) return;
		if (daRating == null) daRating = ratingsData[0]; //because it likes being stupid
		if (!cpuControlled)
		{
			noteDiff = Math.abs(note.strumTime - Conductor.songPosition + ClientPrefs.ratingOffset) / playbackRate;
			final wife:Float = EtternaFunctions.wife3(noteDiff, Conductor.timeScale);

			daRating = Conductor.judgeNote(note, noteDiff, cpuControlled, miss);
			if (sickOnly && (noteDiff > ClientPrefs.sickWindow || noteDiff < -ClientPrefs.sickWindow))
				doDeathCheck(true);

			if (miss) daRating.image = 'miss';
				else if (ratingsData[0].image == 'miss') ratingsData[0].image = !ClientPrefs.noMarvJudge ? 'perfect' : 'sick';

			if (!miss)
			{
				if (!ClientPrefs.complexAccuracy) totalNotesHit += daRating.ratingMod;
				if (ClientPrefs.complexAccuracy) totalNotesHit += wife;
				note.ratingMod = daRating.ratingMod;
				if(!note.ratingDisabled) daRating.increase();
			}
			note.rating = daRating.name;
		}

		if(daRating.noteSplash && !note.noteSplashDisabled && !miss && splashesPerFrame[1] <= 4)
			spawnNoteSplashOnNote(false, note);

		if(!practiceMode && !miss) {
			songScore += daRating.score * (opponentChart ? polyphonyOppo : polyphonyBF);
			if(!cpuControlled && !note.ratingDisabled)
			{
				songHits++;
				totalPlayed++;
				if(!cpuControlled || cpuControlled) {
					RecalculateRating(false);
				}
			}
		}
	}

	var separatedScore:Array<Dynamic> = [];
	private function popUpScore(note:Note = null, ?miss:Bool = false):Void
	{
		popUpsFrame += 1;

		if(ClientPrefs.scoreZoom && scoreTxt != null && !cpuControlled && !miss)
		{
			if(scoreTxtTween != null) {
				scoreTxtTween.cancel();
			}
			scoreTxt.scale.x = 1.075;
			scoreTxt.scale.y = 1.075;
			scoreTxtTween = FlxTween.tween(scoreTxt.scale, {x: 1, y: 1}, 0.2, {
				onComplete: function(twn:FlxTween) {
					scoreTxtTween = null;
				}
			});
		}

		if (!miss && !ffmpegMode) (opponentChart ? opponentVocals : vocals).volume = 1;

		judgeNote(note, miss);

		if (popUpsFrame <= 3)
		{
			if (!ClientPrefs.comboStacking) while (popUpGroup.members.length > 0)
			{
				var spr = popUpGroup.members[0];
				if (spr == null) continue;

				FlxTween.cancelTweensOf(spr);
				popUpGroup.remove(spr, true);
				spr.kill();
			}

			if (showRating && ClientPrefs.ratingPopups && !ClientPrefs.simplePopups) {
				rating = popUpGroup.recycle(Popup);
				rating.setupRating(pixelShitPart1 + daRating.image + pixelShitPart2);
				rating.alphaTween();
				popUpGroup.insert(0, rating);
			}

			if (showComboNum && ClientPrefs.comboPopups && !ClientPrefs.simplePopups)
			{
				var tempCombo:Float = (combo > 0 ? combo : -combo);
				var tempComboAlt:Float = tempCombo;

				separatedScore.resize(0);
				while(tempCombo >= 10)
				{
					separatedScore.unshift(Math.ffloor(tempCombo / 10) % 10);
					tempCombo = Math.ffloor(tempCombo / 10);
				}
				separatedScore.push(tempComboAlt % 10);

				if (combo < 0) separatedScore.unshift("neg");

				for (daLoop=>i in separatedScore)
				{
					numScore = popUpGroup.recycle(Popup);
					numScore.setupNumber(pixelShitPart1 + 'num' + i + pixelShitPart2, daLoop, tempComboAlt);
					if (miss) numScore.color = FlxColor.fromRGB(204, 66, 66);
					numScore.alphaTween(true);
					popUpGroup.insert(0, numScore);
				}
			}

			if (ClientPrefs.showMS && !ClientPrefs.hideHud) {
				msTxt.showHit({
					noteDiff: noteDiff,
					combo: combo,
					rating: daRating.name,
					miss: miss,
					cpuControlled: cpuControlled,
					playbackRate: playbackRate
				});
			}

			if (ClientPrefs.ratingPopups && ClientPrefs.simplePopups && !ClientPrefs.hideHud) {
				judgeTxt.showHit({
					combo: combo,
					rating: daRating.name,
					miss: miss,
					playbackRate: playbackRate
				});
			}
			if (ClientPrefs.ratingPopups && !ClientPrefs.simplePopups) popUpGroup.sort((o, a, b) ->
				{
					return FlxSort.byValues(FlxSort.ASCENDING, a.popTime, b.popTime);
				}
			);
		}
	}

	private function onKeyPress(event:KeyboardEvent):Void
	{
		var eventKey:FlxKey = event.keyCode;
		var key:Int = getKeyFromEvent(eventKey);

		if (!ClientPrefs.controllerMode){
			#if debug
			// Prevents crash specifically on debug without needing to try catch shit
			@:privateAccess if (!FlxG.keys._keyListMap.exists(eventKey))
				return;
			#end

			if (FlxG.keys.checkStatus(eventKey, JUST_PRESSED))
				keyPressed(key);
		}
	}

	public var strumsBlocked:Array<Bool> = [];

	private function keyPressed(key:Int):Void
	{
		if(cpuControlled || paused || key < 0) return;
		if(!generatedMusic || endingSong || boyfriend.stunned) return;

		//more accurate hit time for the ratings?
		var lastTime:Float = Conductor.songPosition;
		if (Conductor.songPosition >= 0)
			Conductor.songPosition = FlxG.sound.music.time;

		var canMiss:Bool = !ClientPrefs.ghostTapping;

		// Find the first two hittable notes in sorted order without allocating and
		// sorting a full array for every key press. Dense charts can have thousands of notes.
		var firstNote:Note = null;
		var secondNote:Note = null;
		var hitCount:Int = 0;
		// Mobile can scan the compact live list instead of every pooled object.
		#if mobile
		#if LUA_ALLOWED
		final hitCandidates:Array<Note> = luaArray.length > 0 ? notes.members : activeChartNotes;
		#else
		final hitCandidates:Array<Note> = activeChartNotes;
		#end
		#else
		final hitCandidates:Array<Note> = notes.members;
		#end

		// A blocked lane or active bot-energy input makes every candidate invalid.
		// Check it once instead of repeating the same branch for every active note.
		if (!usingBotEnergy && !strumsBlocked[key])
		{
			for (candidate in hitCandidates)
			{
				if (candidate == null || !candidate.exists || candidate.noteData != key ||
					!candidate.canBeHit || !candidate.mustPress || candidate.tooLate || candidate.wasGoodHit ||
					candidate.blockHit || candidate.isSustainNote) continue;

				hitCount++;
				if (firstNote == null || (firstNote.lowPriority && !candidate.lowPriority) ||
					(firstNote.lowPriority == candidate.lowPriority && candidate.strumTime < firstNote.strumTime))
				{
					secondNote = firstNote;
					firstNote = candidate;
				}
				else if (secondNote == null || (secondNote.lowPriority && !candidate.lowPriority) ||
					(secondNote.lowPriority == candidate.lowPriority && candidate.strumTime < secondNote.strumTime))
				{
					secondNote = candidate;
				}
			}
		}

		// ezSpam intentionally hits the entire sorted lane; build that list before
		// hit callbacks mutate note state. The normal path never allocates this array.
		var spamNotes:Array<Note> = null;
		if (hitCount > 2 && ClientPrefs.ezSpam)
		{
			spamNotes = [];
			for (candidate in hitCandidates)
			{
				if (candidate != null && candidate.exists && candidate.noteData == key &&
					!usingBotEnergy && !strumsBlocked[key] && candidate.canBeHit && candidate.mustPress &&
					!candidate.tooLate && !candidate.wasGoodHit && !candidate.blockHit && !candidate.isSustainNote)
					spamNotes.push(candidate);
			}
			spamNotes.sort(sortHitNotes);
		}

		if (firstNote != null)
		{
			var funnyNote:Note = firstNote; // front note

			if (secondNote != null)
			{
				var doubleNote:Note = secondNote;
				//if the note has the same notedata and doOppStuff indicator as funnynote, then do the check
				if (doubleNote.noteData == funnyNote.noteData && doubleNote.doOppStuff == funnyNote.doOppStuff)
				{
					// if the note has a 0ms distance (is on top of the current note), kill it
					if (Math.abs(doubleNote.strumTime - funnyNote.strumTime) < 1.0)
						invalidateNote(doubleNote);
					else if (doubleNote.strumTime < funnyNote.strumTime)
						funnyNote = doubleNote;
				}
				else goodNoteHit(doubleNote); //otherwise, hit doubleNote instead of killing it
			}
			goodNoteHit(funnyNote);

			if (spamNotes != null)
				for (i in 1...spamNotes.length) goodNoteHit(spamNotes[i]);
		}
		else {
			#if LUA_ALLOWED
			if (luaArray.length > 0) callOnLuas('onGhostTap', [key]);
			#end
			if (canMiss) noteMissPress(key);
		}

		keysPressed[key] = true;

		//more accurate hit time for the ratings? part 2 (Now that the calculations are done, go back to the time it was before for not causing a note stutter)
		Conductor.songPosition = lastTime;

		var spr:StrumNote = playerStrums.members[key];
		if(strumsBlocked[key] != true && spr != null && spr.animation != null && spr.animation.curAnim.name != 'confirm')
		{
			spr.playAnim('pressed');
			spr.resetAnim = 0;
		}
		callOnLuas('onKeyPress', [key]);
	}

	function sortHitNotes(a:Dynamic, b:Dynamic):Int
	{
		if (a.lowPriority && !b.lowPriority)
			return 1;
		else if (!a.lowPriority && b.lowPriority)
			return -1;

		return FlxSort.byValues(FlxSort.ASCENDING, a.strumTime, b.strumTime);
	}

	private function onKeyRelease(event:KeyboardEvent):Void
	{
		var eventKey:FlxKey = event.keyCode;
		var key:Int = getKeyFromEvent(eventKey);
		// trace('Pressed: ' + eventKey);

		if ((!ClientPrefs.controllerMode) && key > -1)
			keyReleased(key);
	}

	private function keyReleased(key:Int)
	{
		if (cpuControlled || !startedCountdown || paused)
			return;

		var spr:StrumNote = playerStrums.members[key];
		if (spr != null)
		{
			spr.playAnim('static');
			spr.resetAnim = 0;
		}
		callOnLuas('onKeyRelease', [key]);
	}

	public function getKeyFromEvent(key:FlxKey):Int
	{
		if (key != NONE)
			for (i in 0...keysArray.length)
			{
				for (j in 0...keysArray[i].length)
				{
					if (key == keysArray[i][j])
						return i;
				}
			}

		return -1;
	}

	// Check active sustain notes without creating a temporary [notes, sustainNotes] array each frame.
	inline function checkHeldNotes(group:FlxTypedGroup<Note>):Void
	{
		final members:Array<Note> = group.members;
		final length:Int = members.length;
		var i:Int = 0;
		while (i < length)
		{
			final n:Note = members[i++];
			if (n != null && n.exists && n.mustPress && holdArray[n.noteData] &&
				!strumsBlocked[n.noteData] && n.canBeHit && !n.tooLate && !n.wasGoodHit && !n.blockHit)
			{
				goodNoteHit(n);
			}
		}
	}

	// Hold notes
	private function keyShit():Void
	{
		// HOLDING
		parseKeys(holdArray);
		parseKeys(pressArray, '_P');
		parseKeys(releaseArray, '_R');
		strumsHeld = holdArray;
		strumHeldAmount = 0;
		for (i in 0...strumsHeld.length)
		{
			if (strumsHeld[i]) strumHeldAmount++;
		}

		// TO DO: Find a better way to handle controller inputs, this should work for now
		if(ClientPrefs.controllerMode)
		{
			if(pressArray.contains(true))
			{
				for (i in 0...pressArray.length)
				{
					if(pressArray[i] && strumsBlocked[i] != true)
						onKeyPress(new KeyboardEvent(KeyboardEvent.KEY_DOWN, true, true, -1, keysArray[i][0]));
				}
			}
		}

		var char:Character = boyfriend;
		if (opponentChart) char = dad;
		if (startedCountdown && !char.stunned && generatedMusic)
		{
			// Regular notes never contain sustain segments; only scan the sustain
			// group, and only while a lane is actually held by the player.
			if (strumHeldAmount > 0 && !usingBotEnergy)
				checkHeldNotes(sustainNotes);

			if (strumHeldAmount == 0 || endingSong) {
				if (ClientPrefs.charsAndBG) playerDance();
			}

			#if ACHIEVEMENTS_ALLOWED
			else checkForAchievement(['oversinging']);
			#end
		}

		// TO DO: Find a better way to handle controller inputs, this should work for now
		if(ClientPrefs.controllerMode || strumsBlocked.contains(true))
		{
			if(releaseArray.contains(true))
			{
				for (i in 0...releaseArray.length)
				{
					if(releaseArray[i] || strumsBlocked[i] == true)
						onKeyRelease(new KeyboardEvent(KeyboardEvent.KEY_UP, true, true, -1, keysArray[i][0]));
				}
			}
		}
	}

	public function parseKeys(ret:Array<Bool>, ?suffix:String = ''):Void
	{
		switch (suffix)
		{
			case '_P':
				ret[0] = controls.NOTE_LEFT_P;
				ret[1] = controls.NOTE_DOWN_P;
				ret[2] = controls.NOTE_UP_P;
				ret[3] = controls.NOTE_RIGHT_P;
			case '_R':
				ret[0] = controls.NOTE_LEFT_R;
				ret[1] = controls.NOTE_DOWN_R;
				ret[2] = controls.NOTE_UP_R;
				ret[3] = controls.NOTE_RIGHT_R;
			case '':
				ret[0] = controls.NOTE_LEFT;
				ret[1] = controls.NOTE_DOWN;
				ret[2] = controls.NOTE_UP;
				ret[3] = controls.NOTE_RIGHT;
			default:
				for (i in 0...controlArray.length)
					ret[i] = Reflect.getProperty(controls, controlArray[i] + suffix);
		}
	}

	function noteMiss(daNote:Note = null, daNoteAlt:PreloadedChartNote = null):Void { //You didn't hit the key and let it go offscreen, also used by Hurt Notes
		if (daNote != null)
		{
			// trace(daNote.toString());

			if (combo > 0)
				combo = 0;
			else combo -= 1 * (opponentChart ? polyphonyOppo : polyphonyBF);
			if (health > 0 && !usingBotEnergy)
			{
				health -= daNote.missHealth * healthLoss;
			}

			if(instakillOnMiss || sickOnly)
			{
				vocals.volume = opponentVocals.volume = 0;
				doDeathCheck(true);
			}

			songMisses += 1 * (opponentChart ? polyphonyOppo : polyphonyBF);
			if (SONG.needsVoices && !ffmpegMode)
				if (opponentChart && opponentVocals != null && opponentVocals.volume != 0) opponentVocals.volume = 0;
				else if (!opponentChart && vocals.volume != 0 || vocals.volume != 0) vocals.volume = 0;
			if (!practiceMode)
				songScore -= 10 * Std.int((opponentChart ? polyphonyOppo : polyphonyBF));

			totalPlayed++;
			if (missRecalcsPerFrame <= 3) RecalculateRating(true);

			final char:Character = !daNote.gfNote ? !opponentChart ? boyfriend : dad : gf;

			if(char != null && !daNote.noMissAnimation && char.hasMissAnimations && ClientPrefs.charsAndBG)
			{
				var animToPlay:String = singAnimations[Std.int(Math.abs(daNote.noteData))] + 'miss' + daNote.animSuffix;
				char.playAnim(animToPlay, true);
			}
			if (scoreTxtUpdateFrame <= 4 && scoreTxt != null) updateScore();

			daNote.tooLate = true;

			if (usingBotEnergy)
			{
				if (missResetTimer <= 0.1)
				{
					if (!notesBeingMissed) notesBeingMissed = true;
					missResetTimer += 0.01 / playbackRate;
				}
			}

			if (daNote.noteHoldSplash != null) {
				daNote.noteHoldSplash.kill();
			}

			if (stages.length > 0) stagesFunc(function(stage:BaseStage) stage.noteMiss(daNote));
			#if LUA_ALLOWED
			if (luaArray.length > 0) callOnLuas('noteMiss', [luaNoteIndex(daNote), daNote.noteData, daNote.noteType, daNote.isSustainNote]);
			#end
			if (ClientPrefs.missRating && ClientPrefs.ratingPopups) popUpScore(daNote, true);
		}
		if (daNoteAlt != null)
		{
			if (combo > 0)
				combo = 0;
			else combo -= 1 * (opponentChart ? polyphonyOppo : polyphonyBF);
			if (health > 0)
			{
				health -= daNoteAlt.missHealth * healthLoss;
			}

			if(instakillOnMiss)
			{
				(opponentChart ? opponentVocals : vocals).volume = 0;
				doDeathCheck(true);
			}

			songMisses += 1 * (opponentChart ? polyphonyOppo : polyphonyBF);
			(opponentChart ? opponentVocals : vocals).volume = 0;
			if (!practiceMode)
				songScore -= 10 * Std.int((opponentChart ? polyphonyOppo : polyphonyBF));

			totalPlayed++;
			if (missRecalcsPerFrame <= 3) RecalculateRating(true);

			final char:Character = !daNoteAlt.gfNote ? !opponentChart ? boyfriend : dad : gf;

			if(char != null && !daNoteAlt.noMissAnimation && char.hasMissAnimations && ClientPrefs.charsAndBG)
			{
				var animToPlay:String = singAnimations[Std.int(Math.abs(daNoteAlt.noteData))] + 'miss' + daNoteAlt.animSuffix;
				char.playAnim(animToPlay, true);
			}
			if (scoreTxtUpdateFrame <= 4 && scoreTxt != null) updateScore();

			#if LUA_ALLOWED
			if (luaArray.length > 0) callOnLuas('noteMiss', [null, daNoteAlt.noteData, daNoteAlt.noteType, daNoteAlt.isSustainNote]);
			#end
		}
	}

	function noteMissPress(direction:Int = 1):Void //You pressed a key when there was no notes to press for this key
	{
		if(ClientPrefs.ghostTapping) return; //fuck it

		if (!boyfriend.stunned)
		{
			health -= 0.05 * healthLoss;
			if(instakillOnMiss)
			{
				(opponentChart ? opponentVocals : vocals).volume = 0;
				doDeathCheck(true);
			}

			if (combo > 5 && gf != null && gf.animOffsets.exists('sad'))
			{
				gf.playAnim('sad');
			}
			combo = 0;

			if(!practiceMode) songScore -= 10;
			if(!endingSong) {
				songMisses++;
			}
			totalPlayed++;
			RecalculateRating(true);

			FlxG.sound.play(Paths.soundRandom('missnote', 1, 3), FlxG.random.float(0.1, 0.2));

			var char:Character = boyfriend;
			if (opponentChart) char = dad;
			if(char.hasMissAnimations) {
				char.playAnim(singAnimations[Std.int(Math.abs(direction))] + 'miss', true);
			}
			(opponentChart ? opponentVocals : vocals).volume = 0;
		}
		if (scoreTxtUpdateFrame <= 4 && scoreTxt != null) updateScore();

		stagesFunc(function(stage:BaseStage) stage.noteMissPress(direction));
		#if LUA_ALLOWED
		if (luaArray.length > 0) callOnLuas('noteMissPress', [direction]);
		#end
	}

	//This function handles note spawning.
	var NOTE_SPAWN_TIME:Float = 0;
	private var spawnWindowCacheValid:Bool = false;
	private var spawnWindowCacheSongSpeed:Float = 0;
	private var spawnWindowCacheDynamic:Bool = false;
	private var spawnWindowCacheMultiplier:Float = 0;
	private var spawnWindowCacheValue:Float = 0;
	var targetNote:PreloadedChartNote = null;
	var spawnedNote:Note;
	var profDraw:Float = 0;
	var profSpawn:Float = 0;
	var profSkip:Float = 0;
	var profUpdate:Float = 0;
	var profSustain:Float = 0;
	var profSort:Float = 0;
	// Throttle debug text regeneration; profiling numbers remain sampled each frame.
	var renderedStatsTimer:Float = 0;

	// Rolling frame-time window for the optional mobile benchmark overlay.
	// 300 frames provide a recent sample without allocating on every update.
	var frameTimeSamples:Array<Float> = [];
	var frameTimeWriteIndex:Int = 0;
	var frameTimeTotalMs:Float = 0.0;
	var frameStatsRefreshMs:Float = 0.0;
	var lastPerfFrameStamp:Float = 0.0;
	var perfAverageFps:Float = 0.0;
	var perfOnePercentLowFps:Float = 0.0;
	var perfMinimumFps:Float = 0.0;

	function samplePerformanceFrame():Void
	{
		if (!ClientPrefs.showRendered || ffmpegMode)
		{
			if (lastPerfFrameStamp != 0.0)
			{
				frameTimeSamples.resize(0);
				frameTimeWriteIndex = 0;
				frameTimeTotalMs = 0.0;
				frameStatsRefreshMs = 0.0;
				perfAverageFps = perfOnePercentLowFps = perfMinimumFps = 0.0;
			}
			lastPerfFrameStamp = 0.0;
			return;
		}

		final now:Float = haxe.Timer.stamp();
		if (lastPerfFrameStamp > 0.0)
		{
			final frameMs:Float = (now - lastPerfFrameStamp) * 1000.0;
			// Ignore gaps longer than a second, which are usually app suspension,
			// rather than a frame rendered by the game.
			if (frameMs > 0.0 && frameMs <= 1000.0)
			{
				if (frameTimeSamples.length < 300)
				{
					frameTimeSamples.push(frameMs);
					frameTimeTotalMs += frameMs;
				}
				else
				{
					frameTimeTotalMs -= frameTimeSamples[frameTimeWriteIndex];
					frameTimeSamples[frameTimeWriteIndex] = frameMs;
					frameTimeTotalMs += frameMs;
					frameTimeWriteIndex = (frameTimeWriteIndex + 1) % 300;
				}

				final sampleCount:Int = frameTimeSamples.length;
				if (sampleCount > 0 && frameTimeTotalMs > 0.0)
					perfAverageFps = sampleCount * 1000.0 / frameTimeTotalMs;

				frameStatsRefreshMs += frameMs;
				if (sampleCount >= 60 && frameStatsRefreshMs >= 500.0)
				{
					frameStatsRefreshMs = 0.0;
					final sortedFrameTimes:Array<Float> = frameTimeSamples.copy();
					sortedFrameTimes.sort(function(a:Float, b:Float):Int
					{
						return a > b ? -1 : (a < b ? 1 : 0);
					});

					final slowFrameCount:Int = Std.int(Math.max(1, Math.ceil(sortedFrameTimes.length * 0.01)));
					var slowFrameFpsTotal:Float = 0.0;
					for (i in 0...slowFrameCount)
						slowFrameFpsTotal += 1000.0 / sortedFrameTimes[i];

					perfOnePercentLowFps = slowFrameFpsTotal / slowFrameCount;
					perfMinimumFps = 1000.0 / sortedFrameTimes[0];
				}
			}
		}
		lastPerfFrameStamp = now;
	}

	override function draw():Void
	{
		var useAdvancedMobileRenderer:Bool = false;
		#if mobile
		useAdvancedMobileRenderer = ClientPrefs.advancedMobileRenderer;
		#if LUA_ALLOWED
		// Scripted modcharts can customise draw order and camera state. Preserve
		// the original renderer whenever those hooks are active.
		if (luaArray.length > 0) useAdvancedMobileRenderer = false;
		#end
		final useCompactNoteDraw:Bool = useAdvancedMobileRenderer;
		final noteRenderer:mobile.MobileNoteRenderGroup = cast notes;
		final sustainRenderer:mobile.MobileNoteRenderGroup = cast sustainNotes;
		if (noteRenderer.useCompactRendering != useCompactNoteDraw)
		{
			if (!useCompactNoteDraw)
			{
				// Restore the real Flixel member order before returning to the
				// standard renderer.
				final order:Int = ClientPrefs.downScroll ? FlxSort.ASCENDING : FlxSort.DESCENDING;
				if (notes.length > 0) bucketSortNotes(notes, order);
				if (sustainNotes.length > 0) bucketSortNotes(sustainNotes, order);
			}
			noteRenderer.useCompactRendering = useCompactNoteDraw;
			if (useCompactNoteDraw)
			{
				compactActiveChartList(activeChartNotes, false);
				final renderOrder:Int = ClientPrefs.downScroll ? FlxSort.ASCENDING : FlxSort.DESCENDING;
				noteRenderer.rebuildRenderMembers(activeChartNotes, renderOrder);
			}
		}
		if (sustainRenderer.useCompactRendering != useCompactNoteDraw)
		{
			sustainRenderer.useCompactRendering = useCompactNoteDraw;
			if (useCompactNoteDraw)
			{
				compactActiveChartList(activeSustainChartNotes, true);
				final renderOrder:Int = ClientPrefs.downScroll ? FlxSort.ASCENDING : FlxSort.DESCENDING;
				sustainRenderer.rebuildRenderMembers(activeSustainChartNotes, renderOrder);
			}
		}
		#end

		if (ClientPrefs.showRendered)
		{
			final t:Float = haxe.Timer.stamp();
			#if mobile
			if (useAdvancedMobileRenderer)
				mobile.MobileSpriteRenderer.drawMembers(members, cameras, length);
			else
				super.draw();
			#else
			super.draw();
			#end
			profDraw = (haxe.Timer.stamp() - t) * 1000;
		}
		else
		{
			#if mobile
			if (useAdvancedMobileRenderer)
				mobile.MobileSpriteRenderer.drawMembers(members, cameras, length);
			else
				super.draw();
			#else
			super.draw();
			#end
		}
	}

	// Draw notes lane by lane (then by Y). Every lane uses its own colour shader and OpenFL starts a new draw batch each
	// time the shader changes, so sorting by Y alone alternated shaders on almost every note (one draw call per note).
	static function sortByLaneThenY(order:Int, a:Note, b:Note):Int
	{
		if (a == null) return b == null ? 0 : 1;
		if (b == null) return -1;
		final la:Int = a.noteData + (a.mustPress ? 8 : 0);
		final lb:Int = b.noteData + (b.mustPress ? 8 : 0);
		if (la != lb) return la < lb ? -1 : 1;
		return FlxSort.byValues(order, a.y, b.y);
	}

	// Optional overlay mode: depth-sort across all lanes, then use lane as a
	// deterministic tie-breaker. This lets close/stacked arrows visibly overlap.
	static function sortByYThenLane(order:Int, a:Note, b:Note):Int
	{
		if (a == null) return b == null ? 0 : 1;
		if (b == null) return -1;
		// Inline FlxSort.byValues to avoid a helper call for every comparison
		// during dense overlay-chart sorts.
		final yOrder:Int = order == FlxSort.ASCENDING
			? (a.y < b.y ? -1 : (a.y > b.y ? 1 : 0))
			: (a.y > b.y ? -1 : (a.y < b.y ? 1 : 0));
		if (yOrder != 0) return yOrder;
		final la:Int = a.noteData + (a.mustPress ? 8 : 0);
		final lb:Int = b.noteData + (b.mustPress ? 8 : 0);
		return la < lb ? -1 : (la > lb ? 1 : 0);
	}

	static inline function noteComesAfter(a:Note, b:Note, order:Int):Bool
	{
		if (a == null) return b != null;
		if (b == null) return false;
		final laneA:Int = a.noteData + (a.mustPress ? 8 : 0);
		final laneB:Int = b.noteData + (b.mustPress ? 8 : 0);
		if (laneA != laneB) return laneA > laneB;
		// Avoid the generic comparator call in the per-frame insertion-sort hot path.
		return order == FlxSort.ASCENDING ? a.y > b.y : a.y < b.y;
	}

	static function insertionSortNotes(group:FlxTypedGroup<Note>, order:Int):Void
	{
		final members = group.members;
		final length:Int = members.length;
		if (length < 2) return;

		final fallbackLimit:Int = length >> 1;
		var moves:Int = 0;
		var i:Int = 1;
		while (i < length)
		{
			final current:Note = members[i];

			// Most frames have no crossing notes. Check the adjacent pair first and
			// avoid the writes and inner-loop setup when this item is already placed.
			if (!noteComesAfter(members[i - 1], current, order))
			{
				i++;
				continue;
			}

			var j:Int = i - 1;
			while (j >= 0 && noteComesAfter(members[j], current, order))
			{
				members[j + 1] = members[j];
				j--;
				moves++;
				if (moves > fallbackLimit)
				{
					members[j + 1] = current;
					group.sort(sortByLaneThenY, order);
					return;
				}
			}
			members[j + 1] = current;
			i++;
		}
	}

	private inline function noteYComesAfter(a:Note, b:Note, order:Int):Bool
	{
		return order == FlxSort.ASCENDING ? a.y > b.y : a.y < b.y;
	}

	/**
	 * Keep the cheap insertion path for nearly sorted lanes, but fall back to a
	 * stable bottom-up merge when lots of items move. This avoids quadratic
	 * worst-case work on dense/modded charts without changing equal-Y priority.
	 */
	private function sortNoteBucket(bucket:Array<Note>, order:Int):Void
	{
		final length:Int = bucket.length;
		if (length < 2) return;

		final moveLimit:Int = length >> 1;
		var moves:Int = 0;
		var i:Int = 1;
		while (i < length)
		{
			final current:Note = bucket[i];
			if (!noteYComesAfter(bucket[i - 1], current, order))
			{
				i++;
				continue;
			}

			var j:Int = i - 1;
			while (j >= 0 && noteYComesAfter(bucket[j], current, order))
			{
				bucket[j + 1] = bucket[j];
				j--;
				moves++;
				if (moves > moveLimit)
				{
					bucket[j + 1] = current;
					stableMergeSortNoteBucket(bucket, order);
					return;
				}
			}
			bucket[j + 1] = current;
			i++;
		}
	}

	private function stableMergeSortNoteBucket(bucket:Array<Note>, order:Int):Void
	{
		final length:Int = bucket.length;
		if (length < 2) return;

		if (noteSortScratch.length < length)
			noteSortScratch.resize(length);

		var source:Array<Note> = bucket;
		var target:Array<Note> = noteSortScratch;
		var width:Int = 1;
		while (width < length)
		{
			var start:Int = 0;
			while (start < length)
			{
				final middle:Int = start + width < length ? start + width : length;
				final doubleWidth:Int = width * 2;
				final end:Int = start + doubleWidth < length ? start + doubleWidth : length;
				var left:Int = start;
				var right:Int = middle;
				var write:Int = start;

				while (left < middle && right < end)
				{
					// Select the left item on ties to preserve original lane priority.
					if (!noteYComesAfter(source[left], source[right], order))
						target[write++] = source[left++];
					else
						target[write++] = source[right++];
				}
				while (left < middle) target[write++] = source[left++];
				while (right < end) target[write++] = source[right++];
				start = end;
			}

			final temp:Array<Note> = source;
			source = target;
			target = temp;
			width *= 2;
		}

		if (source != bucket)
		{
			var i:Int = 0;
			while (i < length)
			{
				bucket[i] = source[i];
				i++;
			}
		}
	}

	#if mobile
	private static var mobileNoteSortOrder:Int = FlxSort.DESCENDING;

	// Gameplay/update iteration keeps Flixel's exact note order. Only the
	// renderer makes the optional tiny-band palette grouping on its own copy.
	private static var mobileOverlaySortEnabled:Bool = false;

	private static function sortMobileActiveNotes(a:Note, b:Note):Int
	{
		if (a == null) return b == null ? 0 : 1;
		if (b == null) return -1;
		return mobileOverlaySortEnabled
			? sortByYThenLane(mobileNoteSortOrder, a, b)
			: sortByLaneThenY(mobileNoteSortOrder, a, b);
	}

	private inline function refreshMobileNoteRenderer(group:FlxTypedGroup<Note>, order:Int):Void
	{
		final isSustain:Bool = group == sustainNotes;
		final activeList:Array<Note> = isSustain ? activeSustainChartNotes : activeChartNotes;
		activeList.resize(0);

		// The group has just been sorted. Rebuild the live list in that exact order
		// so note-hit callbacks retain their established ordering while skipping pooled entries.
		final members:Array<Note> = group.members;
		var i:Int = 0;
		while (i < members.length)
		{
			final note:Note = members[i++];
			if (note != null && note.exists)
			{
				note.activeListIndex = activeList.length;
				activeList.push(note);
			}
		}
		if (isSustain) activeSustainChartTombstones = 0;
		else activeChartTombstones = 0;

		if (Std.isOfType(group, mobile.MobileNoteRenderGroup))
		{
			final renderer:mobile.MobileNoteRenderGroup = cast group;
			renderer.rebuildRenderMembers(activeList, order);
		}
	}
	#end

	private function bucketSortNotes(group:FlxTypedGroup<Note>, order:Int):Void
	{
		#if mobile
		// The compact live-list order is only used by the opt-in renderer.
		// Native fallback sorts the actual Flixel group members for compatibility.
		var compactActiveOrder:Bool = ClientPrefs.advancedMobileRenderer;
		#if LUA_ALLOWED
		if (luaArray.length > 0) compactActiveOrder = false;
		#end
		if (compactActiveOrder)
		{
			final isSustain:Bool = group == sustainNotes;
			final activeList:Array<Note> = isSustain ? activeSustainChartNotes : activeChartNotes;
			compactActiveChartList(activeList, isSustain);
			if (activeList.length > 1)
			{
				// Keep gameplay callbacks in depth order; the renderer copies this
				// exact order and never regroups or removes overlapping notes.
				mobileNoteSortOrder = order;
				mobileOverlaySortEnabled = ClientPrefs.overlayNotes;
				// Sort only live notes, not dead slots kept in Flixel's pool.
				activeList.sort(sortMobileActiveNotes);

				// Sorting changes array positions, so refresh O(1) removal indices.
				var sortedIndex:Int = 0;
				while (sortedIndex < activeList.length)
				{
					activeList[sortedIndex].activeListIndex = sortedIndex;
					sortedIndex++;
				}
			}
			if (Std.isOfType(group, mobile.MobileNoteRenderGroup))
			{
				final renderer:mobile.MobileNoteRenderGroup = cast group;
				renderer.rebuildRenderMembers(activeList, order);
			}
			return;
		}
		#end

		// Keep the normal lane-batched path as the fast default. Overlay mode
		// deliberately prioritizes visual depth across lanes instead.
		if (ClientPrefs.overlayNotes)
		{
			group.sort(sortByYThenLane, order);
			#if mobile
			refreshMobileNoteRenderer(group, order);
			#end
			return;
		}

		final members:Array<Note> = group.members;
		final length:Int = members.length;
		if (length < 2)
		{
			#if mobile
			refreshMobileNoteRenderer(group, order);
			#end
			return;
		}

		final buckets:Array<Array<Note>> = noteSortBuckets;
		var bucketIndex:Int = 0;
		while (bucketIndex < buckets.length)
		{
			buckets[bucketIndex].resize(0);
			bucketIndex++;
		}

		var nullCount:Int = 0;
		var i:Int = 0;
		while (i < length)
		{
			final note:Note = members[i];
			if (note == null) nullCount++;
			else
			{
				final lane:Int = note.noteData + (note.mustPress ? 8 : 0);
				// Preserve support for unusual modded lane layouts outside the
				// standard 16 buckets rather than changing their draw order.
				if (lane < 0 || lane >= buckets.length)
				{
					insertionSortNotes(group, order);
					#if mobile
					refreshMobileNoteRenderer(group, order);
					#end
					return;
				}
				buckets[lane].push(note);
			}
			i++;
		}

		var outputIndex:Int = 0;
		bucketIndex = 0;
		while (bucketIndex < buckets.length)
		{
			final bucket:Array<Note> = buckets[bucketIndex];
			final bucketLength:Int = bucket.length;
			sortNoteBucket(bucket, order);
			var memberIndex:Int = 0;
			while (memberIndex < bucketLength)
			{
				members[outputIndex++] = bucket[memberIndex++];
			}
			bucketIndex++;
		}
		while (nullCount > 0)
		{
			members[outputIndex++] = null;
			nullCount--;
		}
		#if mobile
		refreshMobileNoteRenderer(group, order);
		#end
	}

	var batchSkips:Bool = false;
	var batchChar:Array<Character> = [null, null];
	var batchIdx:Array<Int> = [0, 0];
	var batchSfx:Array<String> = [null, null];
	var batchNpsGood:Float = 0;
	var batchNpsOpp:Float = 0;

	function queueSkipAnim(slot:Int, char:Character, idx:Int, suffix:String):Void
	{
		if (batchChar[slot] != null && batchChar[slot] != char) flushSkipAnim(slot);
		batchChar[slot] = char;
		batchIdx[slot] = idx;
		batchSfx[slot] = suffix;
	}

	function flushSkipAnim(slot:Int):Void
	{
		if (batchChar[slot] != null)
		{
			batchChar[slot].playAnim(singAnimations[batchIdx[slot]] + batchSfx[slot], true);
			batchChar[slot].holdTimer = 0;
			batchChar[slot] = null;
		}
	}

	private function registerActiveChartNote(note:Note, isSustain:Bool):Void
	{
		if (note.activeListIndex >= 0) return;
		final activeList:Array<Note> = isSustain ? activeSustainChartNotes : activeChartNotes;
		note.activeListIndex = activeList.length;
		activeList.push(note);
	}

	private function compactActiveChartList(activeList:Array<Note>, isSustain:Bool):Void
	{
		var readIndex:Int = 0;
		var writeIndex:Int = 0;
		final length:Int = activeList.length;
		while (readIndex < length)
		{
			final note:Note = activeList[readIndex++];
			if (note != null)
			{
				if (writeIndex != readIndex - 1) activeList[writeIndex] = note;
				note.activeListIndex = writeIndex;
				writeIndex++;
			}
		}
		activeList.resize(writeIndex);
		if (isSustain) activeSustainChartTombstones = 0;
		else activeChartTombstones = 0;
	}

	private function unregisterActiveChartNote(note:Note):Void
	{
		var isSustainList:Bool = note.isSustainNote;
		var activeList:Array<Note> = isSustainList ? activeSustainChartNotes : activeChartNotes;
		var index:Int = note.activeListIndex;
		if (index < 0) return;

		// Keep stable holes instead of swap-removing. This preserves the original
		// note processing order for chords; holes are compacted in occasional linear passes.
		if (index >= activeList.length || activeList[index] != note)
		{
			index = activeList.indexOf(note);
			if (index < 0)
			{
				// Recover if a script changed the note between tap and sustain groups.
				isSustainList = !isSustainList;
				activeList = isSustainList ? activeSustainChartNotes : activeChartNotes;
				index = activeList.indexOf(note);
				if (index < 0)
				{
					note.activeListIndex = -1;
					return;
				}
			}
		}

		activeList[index] = null;
		note.activeListIndex = -1;
		if (isSustainList)
		{
			activeSustainChartTombstones++;
			if (activeSustainChartTombstones >= 64 && activeSustainChartTombstones * 4 >= activeList.length)
				compactActiveChartList(activeList, true);
		}
		else
		{
			activeChartTombstones++;
			if (activeChartTombstones >= 64 && activeChartTombstones * 4 >= activeList.length)
				compactActiveChartList(activeList, false);
		}
	}

	private inline function recycleChartNote(isSustain:Bool):Note
	{
		final group:FlxTypedGroup<Note> = isSustain ? sustainNotes : notes;
		final pool:Array<Note> = isSustain ? freeSustainNotes : freeNotes;
		var note:Note;

		if (pool.length > 0)
		{
			note = pool.pop();
			note.inFreeNotePool = false;
			note.revive();
		}
		else
		{
			note = new Note();
		}

		// KillNotes() removes group members during seeks/loops. Re-add pooled
		// notes only when necessary; normal gameplay keeps them in their group.
		if (!note.inNoteGroup)
		{
			group.add(note);
			note.inNoteGroup = true;
		}
		registerActiveChartNote(note, isSustain);
		// A recycled note may have a different lane/time than its previous life.
		// Mark both mobile render groups for one stable re-sort after spawning.
		noteSortDirty = true;
		return note;
	}

	private inline function canFastSkipBotNotes():Bool
	{
		if (!ClientPrefs.batchBotplaySkips) return false;
		if (!cpuControlled || shouldDrainHealth || opponentDrain) return false;
		if ((boyfriend != null && boyfriend.shakeScreen) || (dad != null && dad.shakeScreen) || (gf != null && gf.shakeScreen))
			return false;
		#if LUA_ALLOWED
		// Skip callbacks and score callbacks must retain their original order.
		if (luaArray.length > 0) return false;
		#end
		return true;
	}

	private inline function canFastSkipBotNote(note:PreloadedChartNote):Bool
	{
		// These common note types have no custom skip behaviour. Keep all special
		// note types on the original path so their exact effects are preserved.
		return note.noteType == null || note.noteType == '' ||
			note.noteType == 'Alt Animation' || note.noteType == 'No Animation';
	}

	// Equivalent to the two noteAlt branches of goodNoteHit/opponentNoteHit for
	// ordinary BotPlay notes. It aggregates counters and skips repeated function
	// dispatch while preserving the last character animation and light-strum.
	private inline function fastSkipBotNote(note:PreloadedChartNote):Bool
	{
		final poly:Float = note.mustPress ? (opponentChart ? polyphonyOppo : polyphonyBF) : polyphonyOppo;
		var refreshScore:Bool = false;

		if (note.mustPress)
		{
			oppTrigger = opponentChart || (bothSides && note.oppNote);
			if (!note.noAnimation && ClientPrefs.charsAndBG)
			{
				playerChar = !note.gfNote ? (!oppTrigger ? boyfriend : dad) : gf;
				if (playerChar != null)
					queueSkipAnim(1, playerChar, note.noteData, note.animSuffix);
			}

			if (!ClientPrefs.showNotes && ClientPrefs.botLightStrum)
			{
				final strumIndex:Int = (note.noteData % 4) + 4;
				if (!strumsHit[strumIndex])
				{
					strumsHit[strumIndex] = true;
					final strum:StrumNote = playerStrums.members[note.noteData];
					if (strum != null)
					{
						strum.playAnim('confirm', true);
						strum.resetAnim = calculateResetTime();
					}
				}
			}

			if (!note.isSustainNote)
			{
				if (combo < 0) combo = 0;
				combo += poly;
				songScore += (ClientPrefs.noMarvJudge ? 350 : 500) * poly;
				totalNotesPlayed += poly;
				if (ClientPrefs.showNPS) batchNpsGood += poly;
				if (poly > 1) totalNotes += poly - 1;
			}
			health += note.hitHealth * healthGain * poly;
		}
		else
		{
			if (!note.noAnimation && ClientPrefs.charsAndBG)
			{
				oppChar = !note.gfNote ? (!opponentChart ? dad : boyfriend) : gf;
				if (oppChar != null)
					queueSkipAnim(0, oppChar, Std.int(Math.abs(note.noteData)), note.animSuffix);
			}

			if (ClientPrefs.opponentLightStrum && !strumsHit[note.noteData % 4] && !ClientPrefs.showNotes)
			{
				strumsHit[note.noteData % 4] = true;
				final strum:StrumNote = opponentStrums.members[note.noteData];
				if (strum != null)
				{
					strum.playAnim('confirm', true);
					strum.resetAnim = calculateResetTime();
				}
			}

			if (!note.isSustainNote)
			{
				if (ClientPrefs.showNPS) batchNpsOpp += poly;
				enemyHits += poly;
				refreshScore = true;
			}
		}

		return refreshScore;
	}

	/**
	 * Reclaim expired NPS history without shifting on every frame. A full
	 * clear happens when all entries expire; partial compaction is amortized
	 * and uses the existing arrays without allocating new ones.
	 */
	private function compactNpsHistory(values:Array<Float>, dates:Array<Float>, startIndex:Int):Int
	{
		final length:Int = dates.length;
		if (startIndex <= 0) return 0;
		if (startIndex >= length)
		{
			values.resize(0);
			dates.resize(0);
			return 0;
		}

		if (startIndex >= 512 && startIndex >= (length - startIndex))
		{
			var readIndex:Int = startIndex;
			var writeIndex:Int = 0;
			while (readIndex < length)
			{
				values[writeIndex] = values[readIndex];
				dates[writeIndex] = dates[readIndex];
				readIndex++;
				writeIndex++;
			}
			values.resize(writeIndex);
			dates.resize(writeIndex);
			return 0;
		}
		return startIndex;
	}

	function spawnNotes()
	{
		profSkip = 0;
		if (unspawnNotes[notesAddedCount] != null)
		{
			//notesAddedCount = 0;
			if (!ClientPrefs.cacheSpawnWindowMath)
		{
			spawnWindowCacheValid = false;
			NOTE_SPAWN_TIME = ClientPrefs.dynamicSpawnTime ? (1800 / songSpeed) : 1800 * ClientPrefs.noteSpawnTime;
		}
		else
		{
			if (!spawnWindowCacheValid || spawnWindowCacheSongSpeed != songSpeed ||
				spawnWindowCacheDynamic != ClientPrefs.dynamicSpawnTime ||
				spawnWindowCacheMultiplier != ClientPrefs.noteSpawnTime)
			{
				spawnWindowCacheSongSpeed = songSpeed;
				spawnWindowCacheDynamic = ClientPrefs.dynamicSpawnTime;
				spawnWindowCacheMultiplier = ClientPrefs.noteSpawnTime;
				spawnWindowCacheValue = ClientPrefs.dynamicSpawnTime ? (1800 / songSpeed) : 1800 * ClientPrefs.noteSpawnTime;
				spawnWindowCacheValid = true;
			}
			NOTE_SPAWN_TIME = spawnWindowCacheValue;
		}
			targetNote = unspawnNotes[notesAddedCount];

			if (targetNote != null && !targetNote.wasHit)
			{
				batchSkips = true; // when thousands of notes are skipped in one frame only the last sing animation per side is shown
				final fastBotSkip:Bool = canFastSkipBotNotes();
				// All callback-free skipped hits in this batch share the same vocal
				// routing. Restore volume once, rather than testing it for every note.
				if (fastBotSkip && SONG.needsVoices && !ffmpegMode)
				{
					if (!opponentChart && opponentVocals != null && opponentVocals.volume != 1)
						opponentVocals.volume = 1;
					else if (vocals.volume != 1)
						vocals.volume = 1;
				}
				var refreshScoreAfterFastSkips:Int = 0;
				final skipProfileStart:Float = ClientPrefs.showRendered ? haxe.Timer.stamp() : 0;
				// Limit normal BotPlay catch-up work per frame on mobile.
				// Very old, ordinary notes can be discarded separately below so they
				// do not keep the unspawn cursor trapped in an obsolete backlog.
				#if mobile
				final maxSkippedNotesPerFrame:Int = 10000;
				var processedSkippedNotes:Int = 0;
				#end
				while (targetNote.strumTime <= Conductor.songPosition - ClientPrefs.noteOffset
					#if mobile
					&& processedSkippedNotes < maxSkippedNotesPerFrame
					#end
				) {
					#if mobile
					processedSkippedNotes++;
					#end
					targetNote.wasHit = true;
					if (fastBotSkip && canFastSkipBotNote(targetNote))
					{
						if (fastSkipBotNote(targetNote)) refreshScoreAfterFastSkips++;
					}
					else
					{
						targetNote.mustPress ? goodNoteHit(null, targetNote) : opponentNoteHit(null, targetNote);
					}
					notesAddedCount++;
					if (unspawnNotes[notesAddedCount] != null) targetNote = unspawnNotes[notesAddedCount];
					else break;
					if (ClientPrefs.showRendered)
					{
						skippedCount++;
						if (skippedCount > maxSkipped) maxSkipped = skippedCount;
					}
				}
				#if mobile
				// BotPlay may forget only ordinary notes that are far beyond any
				// reasonable hit window. Keep special note types on the normal path,
				// and disable this cleanup whenever Lua/shake/drain behavior is active
				// (fastBotSkip is false in those cases).
				if (fastBotSkip && processedSkippedNotes >= maxSkippedNotesPerFrame)
				{
					final lateNoteCutoff:Float = Conductor.songPosition - ClientPrefs.noteOffset - 1500;
					while (unspawnNotes[notesAddedCount] != null)
					{
						final lateNote:PreloadedChartNote = unspawnNotes[notesAddedCount];
						if (lateNote.strumTime > lateNoteCutoff || !canFastSkipBotNote(lateNote))
							break;
						lateNote.wasHit = true;
						notesAddedCount++;
					}
					targetNote = unspawnNotes[notesAddedCount];
				}
				#end
				// The original opponent skip path refreshed score once per eligible
				// hit, up to five times per frame. Preserve that bound and count.
				while (refreshScoreAfterFastSkips > 0 && scoreTxtUpdateFrame <= 4)
				{
					updateScore();
					refreshScoreAfterFastSkips--;
				}

				if (ClientPrefs.showRendered)
					profSkip = (haxe.Timer.stamp() - skipProfileStart) * 1000;

				batchSkips = false;
				flushSkipAnim(0);
				flushSkipAnim(1);
				if (batchNpsGood > 0)
				{
					notesHitArray.push(batchNpsGood);
					npsSum += batchNpsGood;
					notesHitDateArray.push(Conductor.songPosition);
					batchNpsGood = 0;
				}
				if (batchNpsOpp > 0)
				{
					oppNotesHitArray.push(batchNpsOpp);
					oppNpsSum += batchNpsOpp;
					oppNotesHitDateArray.push(Conductor.songPosition);
					batchNpsOpp = 0;
				}
			}

			// If the overdue backlog hit its per-frame budget, do not feed the
			// same overdue notes into the normal visual spawn loop below. That
			// would immediately recreate the original catch-up spike.
			if (unspawnNotes[notesAddedCount] != null)
				targetNote = unspawnNotes[notesAddedCount];
			final overdueBacklog:Bool = targetNote != null && !targetNote.wasHit &&
				targetNote.strumTime <= Conductor.songPosition - ClientPrefs.noteOffset;

			if (!overdueBacklog && targetNote != null)
			{
				// limitNC is maintained as notes are spawned and destroyed. Avoid
				// countLiving() here: it scans every active note on every spawn-window frame.
				while (limitNC < noteLimit && targetNote.strumTime - Conductor.songPosition < (NOTE_SPAWN_TIME / targetNote.multSpeed)) {
					spawnedNote = recycleChartNote(targetNote.isSustainNote);
					spawnedNote.setupNoteData(targetNote);
					spawnedNote.countsTowardLimit = true;

					#if LUA_ALLOWED
				if (!ClientPrefs.noSpawnFunc && luaArray.length > 0) callOnLuas('onSpawnNote', [luaNoteIndex(spawnedNote), targetNote.noteData, targetNote.noteType, targetNote.isSustainNote]);
				#end
					notesAddedCount++; limitNC++;
					if (unspawnNotes[notesAddedCount] != null) targetNote = unspawnNotes[notesAddedCount];
					else break;
				}
			}
		}
	}

	#if mobile
	private inline function updateMobileNoteGroup(group:FlxTypedGroup<Note>, activeList:Array<Note>, elapsed:Float):Void
	{
		#if LUA_ALLOWED
		final members:Array<Note> = luaArray.length > 0 ? group.members : activeList;
		#else
		final members:Array<Note> = activeList;
		#end
		final length:Int = members.length;
		var i:Int = 0;
		while (i < length)
		{
			final note:Note = members[i];
			if (note != null && note.exists && note.alive && note.active)
				note.update(elapsed);
			i++;
		}
	}
	#end

	function updateNote(daNote:Note, playerStrumMembers:Array<StrumNote>, opponentStrumMembers:Array<StrumNote>, frameSongPosition:Float, frameDownScroll:Bool, frameCacheNoteDistance:Bool):Void
	{
			//first, process whether or not the note should be hit. this prevents pointless strum following
			if (!daNote.mustPress && !daNote.hitByOpponent && !daNote.ignoreNote && daNote.strumTime <= Conductor.songPosition)
				opponentNoteHit(daNote);

			if(daNote.mustPress) {
				if((cpuControlled || usingBotEnergy && strumsHeld[daNote.noteData]) && !daNote.wasGoodHit && daNote.strumTime <= Conductor.songPosition && !daNote.ignoreNote)
					goodNoteHit(daNote);
			}
			if (!daNote.exists) return;

			if (ClientPrefs.showRendered)
			{
				amountOfRenderedNotes += daNote.noteDensity;
				if (maxRenderedNotes < amountOfRenderedNotes) maxRenderedNotes = amountOfRenderedNotes;
			}
			final strumMembers:Array<StrumNote> = daNote.mustPress ? playerStrumMembers : opponentStrumMembers;
			final strum:StrumNote = strumMembers[daNote.noteData];
			#if LUA_ALLOWED
			// Lua callbacks may seek or otherwise mutate song position during a frame.
			// Preserve live reads for scripted charts; use the frame snapshot otherwise.
			final noteSongPosition:Float = luaArray.length > 0 ? Conductor.songPosition : frameSongPosition;
			final noteDownScroll:Bool = luaArray.length > 0 ? ClientPrefs.downScroll : frameDownScroll;
			final cacheNoteDistance:Bool = luaArray.length > 0 ? ClientPrefs.cacheNoteDistance : frameCacheNoteDistance;
			#else
			final noteSongPosition:Float = frameSongPosition;
			final noteDownScroll:Bool = frameDownScroll;
			final cacheNoteDistance:Bool = frameCacheNoteDistance;
			#end
			daNote.followStrumAt(strum, songSpeed, noteSongPosition, noteDownScroll, cacheNoteDistance);
			if (daNote.isSustainNote && strum != null)
				daNote.clipToStrumNote(strum);

			if (Conductor.songPosition > noteKillOffset + daNote.strumTime)
			{
				if (daNote.mustPress && (!(cpuControlled || usingBotEnergy && strumsHeld[daNote.noteData]) || cpuControlled) && !daNote.ignoreNote && !endingSong && !daNote.wasGoodHit) {
					noteMiss(daNote);
				}
				invalidateNote(daNote);
			}
	}

	var oppTrigger:Bool = false;
	var doGf:Bool = false;
	var playerChar = null;
	var canPlay = true;
	var holdAnim:String = '';
	var animToPlay:String = 'singLEFT';
	var animCheck:String = 'hey';
	function goodNoteHit(note:Note, noteAlt:PreloadedChartNote = null):Void
	{
		if (note != null)
		{
			if (opponentChart || bothSides && note.doOppStuff) {
				if (songName != 'tutorial' && !camZooming)
					camZooming = true;
			}
			if(!ffmpegMode && (note.wasGoodHit || cpuControlled && note.ignoreNote)) return;

			if (ClientPrefs.hitsoundVolume > 0 && !note.hitsoundDisabled && !note.isSustainNote)
			{
				hitsound.play(true);
				hitsound.pitch = playbackRate;

				// Keep the audio hit, but avoid allocating a sprite, tween and completion
				// closure for every BotPlay hit when the mobile low-lag preset is active.
				if (!cpuControlled || !ClientPrefs.lessBotLag)
				{
					// Check disk only once; the cached result is valid for this PlayState.
					if (!hitsoundImageChecked)
					{
						hitsoundImageChecked = true;
						hitsoundImageShared = FileSystem.exists('assets/shared/images/' + hitsoundImageToLoad + '.png');
						hitsoundImageMod = FileSystem.exists(Paths.modFolders('images/' + hitsoundImageToLoad + '.png'));
					}
					if ((hitsoundImageShared || hitsoundImageMod) && hitImagesFrame < 4)
					{
						hitImagesFrame++;
						final hitImage:FlxSprite = new FlxSprite().loadGraphic(Paths.image(hitsoundImageToLoad));
						hitsoundImage = hitImage;
						hitImage.antialiasing = ClientPrefs.globalAntialiasing;
						hitImage.scrollFactor.set();
						hitImage.setGraphicSize(Std.int(hitImage.width / FlxG.camera.zoom));
						hitImage.updateHitbox();
						hitImage.screenCenter();
						hitImage.alpha = 1;
						hitImage.cameras = [camGame];
						add(hitImage);
						FlxTween.tween(hitImage, {alpha: 0}, 1 / (SONG.bpm/100) / playbackRate, {
							onComplete: function(tween:FlxTween)
							{
								remove(hitImage, true);
								hitImage.destroy();
							}
						});
					}
				}
			}

			if(!note.hitCausesMiss) {
				if (!note.isSustainNote)
				{
					if (combo < 0) combo = 0;
					if ((opponentChart ? polyphonyOppo : polyphonyBF) > 1 && !note.isSustainNote) totalNotes += polyphonyBF - 1;
					missCombo = 0;
					combo += 1 * (opponentChart ? polyphonyOppo : polyphonyBF);
					totalNotesPlayed += 1 * (opponentChart ? polyphonyOppo : polyphonyBF);
					if (ClientPrefs.showNPS) { //i dont think we should be pushing to 2 arrays at the same time but oh well
						notesHitArray.push(1 * (opponentChart ? polyphonyOppo : polyphonyBF));
						npsSum += 1 * (opponentChart ? polyphonyOppo : polyphonyBF);
						notesHitDateArray.push(Conductor.songPosition);
					}
					if (!ClientPrefs.lessBotLag) popUpScore(note);
					else judgeNote(note);
					maxCombo = Math.max(maxCombo, combo);
				}

				if (!usingBotEnergy) health += note.hitHealth * healthGain * (opponentChart ? polyphonyOppo : polyphonyBF);

				if (bothSides) oppTrigger = bothSides && note.doOppStuff;
				else if (opponentChart && !oppTrigger) oppTrigger = true;
				doGf = note.gfNote;

				if(!note.noAnimation && ClientPrefs.charsAndBG) {
					animToPlay = singAnimations[Std.int(Math.abs(note.noteData))];

					playerChar = (doGf ? gf : (!oppTrigger ? boyfriend : dad));
					animCheck = (playerChar != gf ? 'hey' : 'cheer');
					if (note.animSuffix.length > 0 && playerChar.hasAnimation(animToPlay + note.animSuffix))
						animToPlay = singAnimations[Std.int(Math.abs(note.noteData))] + note.animSuffix;

					if (playerChar != null)
					{
						canPlay = (!note.isSustainNote || ClientPrefs.oldSusStyle && note.isSustainNote);
						if(note.isSustainNote)
						{
							holdAnim = animToPlay + '-hold';
							if(playerChar.animation.exists(holdAnim)) animToPlay = holdAnim;
							if(playerChar.getAnimationName() == holdAnim || playerChar.getAnimationName() == holdAnim + '-loop')
								canPlay = false;
						}

						if(canPlay) playerChar.playAnim(animToPlay, true);
						playerChar.holdTimer = 0;

						switch (note.noteType)
						{
							case 'Hey!':
								if(playerChar.hasAnimation(animCheck))
								{
									playerChar.playAnim(animCheck, true);
									playerChar.specialAnim = true;
									playerChar.heyTimer = 0.6;
								}
							case 'Cross Fade': // CF note
								if (ClientPrefs.crossFadeMode != 'Off')
								{
									new CrossFade(boyfriend, grpBFCrossFade, false);
								}
							case 'GF Cross Fade': // GFCF note
								if (ClientPrefs.crossFadeMode != 'Off')
								{
									new CrossFade(gf, grpGFCrossFade, false);
								}
						}
					}
				}

				var curSection:Int = Math.floor(curStep / 16);
				if (SONG.notes[curSection] != null)
				{
					if (SONG.notes[curSection].crossFade)
					{
						if (ClientPrefs.crossFadeMode != 'Off')
						{
							new CrossFade(boyfriend, grpBFCrossFade, false);
						}
					}
				}

				if((cpuControlled || usingBotEnergy && strumsHeld[note.noteData]) && ClientPrefs.botLightStrum && !strumsHit[(note.noteData % 4) + 4]) {
					strumsHit[(note.noteData % 4) + 4] = true;

					if(playerStrums.members[note.noteData] != null) {
						if (ClientPrefs.noteColorStyle != 'Normal' && ClientPrefs.showNotes && ClientPrefs.enableColorShader)
							playerStrums.members[note.noteData].playAnim('confirm', true, note.rgbShader.r, note.rgbShader.g, note.rgbShader.b);
						else
							playerStrums.members[note.noteData].playAnim('confirm', true);

						playerStrums.members[note.noteData].resetAnim = calculateResetTime();
					}
				} else if (ClientPrefs.playerLightStrum && !cpuControlled) {
					final spr = playerStrums.members[note.noteData];
					if(spr != null)
					{
						if (ClientPrefs.noteColorStyle != 'Normal' && ClientPrefs.showNotes && ClientPrefs.enableColorShader)
							spr.playAnim('confirm', true, note.rgbShader.r, note.rgbShader.g, note.rgbShader.b);
						else
							spr.playAnim('confirm', true);
					}
				}
			}
			else
			{
				if(!note.noMissAnimation)
				{
					playerChar = boyfriend;
					switch(note.noteType)
					{
						case 'Hurt Note':
							if(playerChar.hasAnimation('hurt'))
							{
								playerChar.playAnim('hurt', true);
								playerChar.specialAnim = true;
							}
					}
				}

				noteMiss(note);
				if(!note.noteSplashData.disabled && !note.isSustainNote) spawnNoteSplashOnNote(false, note);
			}

			if (playerChar != null && playerChar.shakeScreen)
			{
				camGame.shake(playerChar.shakeIntensity, playerChar.shakeDuration / playbackRate);
				camHUD.shake(playerChar.shakeIntensity / 2, playerChar.shakeDuration / playbackRate);
			}
			note.wasGoodHit = true;
			if (!ClientPrefs.lessBotLag && ClientPrefs.noteSplashes && note.isSustainNote && splashesPerFrame[3] <= 4) spawnHoldSplashOnNote(note);
			if (SONG.needsVoices && !ffmpegMode)
				if (opponentChart && opponentVocals != null && opponentVocals.volume != 1) opponentVocals.volume = 1;
				else if (!opponentChart && vocals.volume != 1 || vocals.volume != 1) vocals.volume = 1;

			if (!notesBeingHit && usingBotEnergy)
			{
				notesBeingHit = true;
				hitResetTimer = 0.3 / playbackRate;
			}

			if (!ClientPrefs.noHitFuncs)
			{
				#if LUA_ALLOWED
				if (luaArray.length > 0) callOnLuas((oppTrigger ? 'opponentNoteHit' : 'goodNoteHit'), [luaNoteIndex(note), Math.abs(note.noteData), note.noteType, note.isSustainNote]);
				#end
				if (stages.length > 0) stagesFunc(function(stage:BaseStage) (oppTrigger ? stage.opponentNoteHit(note) : stage.goodNoteHit(note)));
			}

			if (!note.isSustainNote) invalidateNote(note);
			if (scoreTxtUpdateFrame <= 4) updateScore();
			return;
		}
		if (noteAlt != null)
		{
			oppTrigger = opponentChart || bothSides && noteAlt.oppNote;
			if(noteAlt.noteType == 'Hey!')
			{
				playerChar = !noteAlt.gfNote ? oppTrigger ? dad : boyfriend : gf;
				if (playerChar.hasAnimation('hey')) {
					playerChar.playAnim('hey', true);
					playerChar.specialAnim = true;
					playerChar.heyTimer = 0.6;
				}
			}
			if(!noteAlt.noAnimation && ClientPrefs.charsAndBG) {
				playerChar = !noteAlt.gfNote ? oppTrigger ? dad : boyfriend : gf;
				if (playerChar != null)
				{
					if (batchSkips) queueSkipAnim(1, playerChar, noteAlt.noteData, noteAlt.animSuffix);
					else
					{
						playerChar.playAnim(singAnimations[(noteAlt.noteData)] + noteAlt.animSuffix, true);
						playerChar.holdTimer = 0;
					}
				}
			}
			if(cpuControlled && !ClientPrefs.showNotes) {
				if (ClientPrefs.botLightStrum && !strumsHit[(noteAlt.noteData % 4) + 4])
				{
					strumsHit[(noteAlt.noteData % 4) + 4] = true;
					playerStrums.members[noteAlt.noteData].playAnim('confirm', true);
					playerStrums.members[noteAlt.noteData].resetAnim = calculateResetTime();
				}
			}
			if (!noteAlt.isSustainNote && cpuControlled)
			{
				combo += 1 * (opponentChart ? polyphonyOppo : polyphonyBF);
				songScore += (ClientPrefs.noMarvJudge ? 350 : 500) * (opponentChart ? polyphonyOppo : polyphonyBF);
				totalNotesPlayed += 1 * (opponentChart ? polyphonyOppo : polyphonyBF);
				if (ClientPrefs.showNPS) {
					if (batchSkips) batchNpsGood += 1 * (opponentChart ? polyphonyOppo : polyphonyBF); // added as ONE entry after the skip loop
					else {
						notesHitArray.push(1 * (opponentChart ? polyphonyOppo : polyphonyBF));
						npsSum += 1 * (opponentChart ? polyphonyOppo : polyphonyBF);
						notesHitDateArray.push(Conductor.songPosition);
					}
				}
				if ((opponentChart ? polyphonyOppo : polyphonyBF) > 1) totalNotes += (opponentChart ? polyphonyOppo : polyphonyBF) - 1;
			}
			#if LUA_ALLOWED
			if (!ClientPrefs.noSkipFuncs && luaArray.length > 0) callOnLuas((oppTrigger ? 'opponentNoteSkip' : 'goodNoteSkip'), [null, Math.abs(noteAlt.noteData), noteAlt.noteType, noteAlt.isSustainNote]);
			#end
			health += noteAlt.hitHealth * healthGain * (opponentChart ? polyphonyOppo : polyphonyBF);
			if (!ffmpegMode)
			{
				final voc = (opponentChart ? opponentVocals : vocals);
				if (voc != null && voc.volume != 1) voc.volume = 1;
			}
		}
		return;
	}

	var oppChar = null;
	var gfTrigger:Bool = false;
	function opponentNoteHit(daNote:Note, noteAlt:PreloadedChartNote = null):Void
	{
		if (daNote != null)
		{
			if (!opponentChart && songName != 'tutorial' && !camZooming)
				camZooming = true;

			if(daNote.noteType == 'Hey!')
			{
				oppChar = !daNote.gfNote ? !opponentChart ? dad : boyfriend : gf;
				if (oppChar.hasAnimation('hey')) {
					oppChar.playAnim('hey', true);
					oppChar.specialAnim = true;
					oppChar.heyTimer = 0.6;
				}
			} else if(!daNote.noAnimation && ClientPrefs.charsAndBG) {
				if (SONG.notes[curSection] != null)
				{
					if (SONG.notes[curSection].crossFade)
					{
						if (ClientPrefs.crossFadeMode != 'Off')
						{
							new CrossFade(dad, grpCrossFade);
						}
					}
				}

				if (daNote.noteType == 'Cross Fade')
				{
					if (ClientPrefs.crossFadeMode != 'Off')
					{
						new CrossFade(dad, grpCrossFade);
					}
				}

				if (daNote.noteType == 'GF Cross Fade')
				{
					if (ClientPrefs.crossFadeMode != 'Off')
					{
						new CrossFade(gf, grpGFCrossFade, false);
					}
				}
				oppChar = !daNote.gfNote ? !opponentChart ? dad : boyfriend : gf;
				animToPlay = singAnimations[Std.int(Math.abs(daNote.noteData))];

				if (daNote.animSuffix.length > 0 && oppChar.hasAnimation(animToPlay + daNote.animSuffix))
					animToPlay = singAnimations[Std.int(Math.abs(daNote.noteData))] + daNote.animSuffix;

				if (oppChar != null)
				{
					canPlay = (!daNote.isSustainNote || ClientPrefs.oldSusStyle && daNote.isSustainNote);
					if(daNote.isSustainNote)
					{
						holdAnim = animToPlay + '-hold';
						if(oppChar.animation.exists(holdAnim)) animToPlay = holdAnim;
						if(oppChar.getAnimationName() == holdAnim || oppChar.getAnimationName() == holdAnim + '-loop')
							canPlay = false;
					}

					if(canPlay) oppChar.playAnim(animToPlay, true);
					oppChar.holdTimer = 0;
				}
			}

			if (!daNote.isSustainNote)
			{
				if (ClientPrefs.showNPS) { //i dont think we should be pushing to 2 arrays at the same time but oh well
					oppNotesHitArray.push(1 * polyphonyOppo);
					oppNpsSum += 1 * polyphonyOppo;
					oppNotesHitDateArray.push(Conductor.songPosition);
				}
				enemyHits += 1 * polyphonyOppo;
				invalidateNote(daNote);
			}

			if(ClientPrefs.oppNoteSplashes && (!cpuControlled || !ClientPrefs.lessBotLag) && !daNote.isSustainNote && splashesPerFrame[0] <= 4)
				spawnNoteSplashOnNote(true, daNote);

			if (SONG.needsVoices && !ffmpegMode)
				if (!opponentChart && opponentVocals != null && opponentVocals.volume != 1) opponentVocals.volume = 1;
				else if (opponentChart && vocals.volume != 1 || vocals.volume != 1) vocals.volume = 1;

			if (polyphonyOppo > 1 && !daNote.isSustainNote) opponentNoteTotal += polyphonyOppo - 1;

			if (ClientPrefs.opponentLightStrum && !strumsHit[daNote.noteData % 4])
			{
				strumsHit[daNote.noteData % 4] = true;

				if (ClientPrefs.noteColorStyle != 'Normal' && ClientPrefs.showNotes && ClientPrefs.enableColorShader)
					opponentStrums.members[daNote.noteData].playAnim('confirm', true, daNote.rgbShader.r, daNote.rgbShader.g, daNote.rgbShader.b);
				else
					opponentStrums.members[daNote.noteData].playAnim('confirm', true);

				opponentStrums.members[daNote.noteData].resetAnim = calculateResetTime();
			}
			daNote.hitByOpponent = true;

			if (ClientPrefs.oppNoteSplashes && (!cpuControlled || !ClientPrefs.lessBotLag) && daNote.isSustainNote && splashesPerFrame[2] <= 4) spawnHoldSplashOnNote(daNote, true);

			if (!ClientPrefs.noHitFuncs)
			{
				#if LUA_ALLOWED
				if (luaArray.length > 0) callOnLuas((!opponentChart ? 'opponentNoteHit' : 'goodNoteHit'), [luaNoteIndex(daNote), Math.abs(daNote.noteData), daNote.noteType, daNote.isSustainNote]);
				#end
				if (stages.length > 0) stagesFunc(function(stage:BaseStage) (!opponentChart ? stage.opponentNoteHit(daNote) : stage.goodNoteHit(daNote)));
			}

			if (shouldDrainHealth && health > (healthDrainFloor * polyphonyOppo) && !practiceMode || opponentDrain && practiceMode)
				health -= (opponentDrain ? daNote.hitHealth : healthDrainAmount) * hpDrainLevel * polyphonyOppo;

			if (oppChar != null && oppChar.shakeScreen)
			{
				camGame.shake(oppChar.shakeIntensity, oppChar.shakeDuration / playbackRate);
				camHUD.shake(oppChar.shakeIntensity / 2, oppChar.shakeDuration / playbackRate);
			}
			if (scoreTxtUpdateFrame <= 4) updateScore();
			return;
		}
		if (noteAlt != null)
		{
			if(noteAlt.noteType == 'Hey!')
			{
				oppChar = !noteAlt.gfNote ? !opponentChart ? dad : boyfriend : gf;
				if (oppChar.animOffsets.exists('hey')) {
					oppChar.playAnim('hey', true);
					oppChar.specialAnim = true;
					oppChar.heyTimer = 0.6;
				}
			}
			if(!noteAlt.noAnimation && ClientPrefs.charsAndBG) {
				oppChar = !noteAlt.gfNote ? !opponentChart ? dad : boyfriend : gf;
				if (oppChar != null)
				{
					if (batchSkips) queueSkipAnim(0, oppChar, Std.int(Math.abs(noteAlt.noteData)), noteAlt.animSuffix);
					else
					{
						oppChar.playAnim(singAnimations[Std.int(Math.abs(noteAlt.noteData))] + noteAlt.animSuffix, true);
						oppChar.holdTimer = 0;
					}
				}
			}
			if (ClientPrefs.opponentLightStrum && !strumsHit[noteAlt.noteData % 4] && !ClientPrefs.showNotes)
			{
				strumsHit[noteAlt.noteData % 4] = true;
				opponentStrums.members[noteAlt.noteData].playAnim('confirm', true);
				opponentStrums.members[noteAlt.noteData].resetAnim = calculateResetTime();
			}
			if (!noteAlt.isSustainNote)
			{
				if (ClientPrefs.showNPS) {
					if (batchSkips) batchNpsOpp += 1 * polyphonyOppo; // added as ONE entry after the skip loop
					else {
						oppNotesHitArray.push(1 * polyphonyOppo);
						oppNpsSum += 1 * polyphonyOppo;
						oppNotesHitDateArray.push(Conductor.songPosition);
					}
				}
				enemyHits += 1 * polyphonyOppo;

				if (scoreTxtUpdateFrame <= 4) updateScore();

				if (shouldDrainHealth && health > healthDrainFloor && !practiceMode || opponentDrain && practiceMode)
					health -= (opponentDrain ? noteAlt.hitHealth : healthDrainAmount) * hpDrainLevel * polyphonyOppo;
			}
			if ((!noteAlt.gfNote ? !opponentChart ? dad : boyfriend : gf) != null && (!noteAlt.gfNote ? !opponentChart ? dad : boyfriend : gf).shakeScreen)
			{
				oppChar = !noteAlt.gfNote ? !opponentChart ? dad : boyfriend : gf;
				camGame.shake(oppChar.shakeIntensity, oppChar.shakeDuration / playbackRate);
				camHUD.shake(oppChar.shakeIntensity / 2, oppChar.shakeDuration / playbackRate);
			}
			#if LUA_ALLOWED
			if (!ClientPrefs.noSkipFuncs && luaArray.length > 0) callOnLuas((!opponentChart ? 'opponentNoteSkip' : 'goodNoteSkip'), [null, Math.abs(noteAlt.noteData), noteAlt.noteType, noteAlt.isSustainNote]);
			#end
			if (SONG.needsVoices && !ffmpegMode)
				if (!opponentChart && opponentVocals != null && opponentVocals.volume != 1) opponentVocals.volume = 1;
				else if (opponentChart && vocals.volume != 1 || vocals.volume != 1) vocals.volume = 1;
		}
		return;
	}

	public function invalidateNote(note:Note):Void {
		// flag instead of killNotes.contains(): scanning the whole list for every note was O(n^2) with thousands of notes
		if (!note.inKillQueue)
		{
			note.inKillQueue = true;
			killNotes.push(note);
		}
	}

	var noteKill:Note = null;
	public function destroyNotes():Void
	{
		// This runs every frame. Reuse the queue storage and avoid allocating an
		// Iterator and a replacement Array when there are no notes to destroy.
		var i:Int = 0;
		while (i < killNotes.length)
		{
			noteKill = killNotes[i++];
			noteKill.inKillQueue = false;
			if (noteKill.countsTowardLimit)
			{
				noteKill.countsTowardLimit = false;
				if (limitNC > 0) limitNC--;
			}
			unregisterActiveChartNote(noteKill);
			noteKill.kill();
			if (!noteKill.inFreeNotePool)
			{
				noteKill.inFreeNotePool = true;
				(noteKill.isSustainNote ? freeSustainNotes : freeNotes).push(noteKill);
			}
		}
		killNotes.resize(0);
	}

	public function spawnHoldSplashOnNote(note:Note, ?isDad:Bool = false) {
		if (!ClientPrefs.noteSplashes || note == null || !note.alive)
			return;

		splashesPerFrame[(isDad ? 2 : 3)] += 1;

		if (note != null) {
			var strum:StrumNote = (isDad ? playerStrums : opponentStrums).members[note.noteData];
			final susLength:Float = (!note.isSustainNote ? note.sustainLength : note.parentSL);
			final tailLength:Int = Math.floor(susLength / Conductor.stepCrochet);

			if(strum != null && tailLength != 0)
				spawnHoldSplash(note);
		}
	}

	public function spawnHoldSplash(note:Note) {
		var end:Note = note;
		var splash:SustainSplash = grpHoldSplashes.recycle(SustainSplash);
		splash.setupSusSplash((note.mustPress ? playerStrums : opponentStrums).members[note.noteData], note, playbackRate);
		grpHoldSplashes.add(end.noteHoldSplash = splash);
	}

	public function spawnNoteSplashOnNote(isDad:Bool, note:Note) {
		if(ClientPrefs.noteSplashes && note != null) {
			splashesPerFrame[(isDad ? 0 : 1)] += 1;
			final strum:StrumNote = !isDad ? playerStrums.members[note.noteData] : opponentStrums.members[note.noteData];
			if(strum != null)
				spawnNoteSplash(strum.x, strum.y, note.noteData, note);
		}
	}

	public function spawnNoteSplash(x:Float, y:Float, data:Int, ?note:Note = null) {
		var splash:NoteSplash = grpNoteSplashes.recycle(NoteSplash);
		splash.setupNoteSplash(x, y, data, note);
		grpNoteSplashes.add(splash);
	}

	override function destroy() {
		#if LUA_ALLOWED
		for (lua in luaArray) {
			lua.call('onDestroy', []);
			lua.stop();
		}
		luaArray = [];
		FunkinLua.customFunctions.clear();
		FunkinLua.registeredFunctions.clear();
		#end

		if (camFollow != null) camFollow.put();

		/*
		#if HSCRIPT_ALLOWED
		if(FunkinLua.hscript != null) FunkinLua.hscript = null;
		#end
		*/

		stagesFunc(function(stage:BaseStage) stage.destroy());

		if(!ClientPrefs.controllerMode)
		{
			FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
			FlxG.stage.removeEventListener(KeyboardEvent.KEY_UP, onKeyRelease);
		}
		FlxG.animationTimeScale = 1;
		FlxG.sound.music.pitch = 1;
		cpp.vm.Gc.enable(true);
		KillNotes();
		unspawnNotes = [];
		eventNotes = [];
		MusicBeatState.windowNamePrefix = Assets.getText(Paths.txt("windowTitleBase", "preload"));
		if(ffmpegMode) {
			if (FlxG.fixedTimestep) {
				FlxG.fixedTimestep = false;
				FlxG.animationTimeScale = 1;
			}
			if(unlockFPS) {
				FlxG.drawFramerate = ClientPrefs.framerate;
				FlxG.updateFramerate = ClientPrefs.framerate;
			}
		}

		Paths.noteSkinFramesMap.clear();
		Paths.noteSkinAnimsMap.clear();
		Paths.splashSkinFramesMap.clear();
		Paths.splashSkinAnimsMap.clear();
		Paths.splashConfigs.clear();
		Paths.splashAnimCountMap.clear();
		Note.globalRgbShaders = [];
		backend.NoteTypesConfig.clearNoteTypesData();

		#if mobile
		mobile.MobileSpriteRenderer.clearSceneTypeCache();
		#end

		if (motionBlurShaderAttached && camGame != null && motionBlurShader != null)
			camGame.removeShader(motionBlurShader);
		motionBlurShaderAttached = false;
		motionBlurShader = null;
		super.destroy();
	}

	override function stepHit()
	{
		super.stepHit();

		if (tankmanAscend)
		{
			if (curStep >= 896 && curStep <= 1152) moveCameraSection();
			switch (curStep)
			{
				case 896:
					{
						if (!opponentChart) {
								opponentStrums.forEachAlive(function(daNote:FlxSprite)
								{
									FlxTween.tween(daNote, {alpha: 0}, 0.5, {ease: FlxEase.expoOut,});
								});
							}
						for (i in [EngineWatermark, timeBarBG, timeTxt, timeBarBG, scoreTxt, healthBarBG, healthBar, iconP1, iconP2]) {
							if (i != null) FlxTween.tween(i, {alpha: 0}, 0.5, {ease: FlxEase.expoOut});
						}
						dad.velocity.y = -35;
					}
				case 906:
					{
						if (!opponentChart) {
						playerStrums.forEachAlive(function(daNote:FlxSprite)
						{
							FlxTween.tween(daNote, {alpha: 0}, 0.5, {ease: FlxEase.expoOut,});
						});
						} else {
						opponentStrums.forEachAlive(function(daNote:FlxSprite)
						{
							FlxTween.tween(daNote, {alpha: 0}, 0.5, {ease: FlxEase.expoOut,});
						});
						}
					}
				case 1020:
					{
						if (!opponentChart) {
						playerStrums.forEachAlive(function(daNote:FlxSprite)
						{
							FlxTween.tween(daNote, {alpha: 1}, 0.5, {ease: FlxEase.expoOut,});
						});
						}
					}
				case 1024:
						if (opponentChart) {
						playerStrums.forEachAlive(function(daNote:FlxSprite)
						{
							FlxTween.tween(daNote, {alpha: 0}, 0.5, {ease: FlxEase.expoOut,});
						});
						}
					dad.velocity.y = 0;
					boyfriend.velocity.y = -33.5;
				case 1148:
					{
						if (opponentChart) {
						playerStrums.forEachAlive(function(daNote:FlxSprite)
						{
							FlxTween.tween(daNote, {alpha: 1}, 0.5, {ease: FlxEase.expoOut,});
						});
						}
					}
				case 1151:
					cameraSpeed = 100;
				case 1152:
					{
						FlxG.camera.flash(FlxColor.WHITE, 1);
						for (i in [EngineWatermark, timeBarBG, timeTxt, timeBarBG, scoreTxt, healthBarBG, healthBar, iconP1, iconP2]) {
							if (i != null) FlxTween.tween(i, {alpha: 1}, 0.5, {ease: FlxEase.expoOut});
						}
						opponentStrums.forEachAlive(function(daNote:FlxSprite)
						{
							FlxTween.tween(daNote, {alpha: 1}, 0.5, {ease: FlxEase.expoOut,});
						});
						dad.x = 100;
						dad.y = 280;
						boyfriend.x = 810;
						boyfriend.y = 450;
						dad.velocity.y = 0;
						boyfriend.velocity.y = 0;
					}
				case 1153:
					cameraSpeed = 1;
			}
		}

		setOnLuas('curStep', curStep);
		callOnLuas('onStepHit');
	}

	var lastBeatHit:Int = -1;
	var twisted = false;

	override function beatHit()
	{
		super.beatHit();

		if (lastBeatHit == curBeat) return;

		if (curBeat % 32 == 0 && randomSpeedThing)
		{
			var randomShit = FlxMath.roundDecimal(FlxG.random.float(minSpeed, maxSpeed), 2);
			lerpSongSpeed(randomShit, 1);
		}
		if (camZooming && !endingSong && !startingSong && camHUD.zoom < 1.35 && usingBopIntervalEvent && ClientPrefs.camZooms && (curBeat % camBopInterval == 0))
		{
			camBopFactor += 0.015 * camBopIntensity;
			camHUD.zoom += 0.03 * camBopIntensity;
		} /// WOOO YOU CAN NOW MAKE IT AWESOME

		if (camTwist && curBeat % gfSpeed == 0)
		{
			doTwist();
		}

		if (iconP1.visible || iconP2.visible)
			bopIcons();

		if (ClientPrefs.charsAndBG) characterBopper(curBeat);
		lastBeatHit = curBeat;

		setOnLuas('curBeat', curBeat); //DAWGG?????
		callOnLuas('onBeatHit');
	}
	public function characterBopper(beat:Int):Void
	{
		if (gf != null && beat % Math.round(gfSpeed * gf.danceEveryNumBeats) == 0 && !gf.getAnimationName().startsWith('sing') && !gf.stunned)
			gf.dance();
		if (boyfriend != null && beat % boyfriend.danceEveryNumBeats == 0 && !boyfriend.getAnimationName().startsWith('sing') && !boyfriend.stunned)
			boyfriend.dance();
		if (dad != null && beat % dad.danceEveryNumBeats == 0 && !dad.getAnimationName().startsWith('sing') && !dad.stunned)
			dad.dance();
	}

	public function playerDance():Void
	{
		var char = (opponentChart ? dad : boyfriend);
		var anim:String = char.getAnimationName();
		if(char.holdTimer > Conductor.stepCrochet * (0.0011 #if FLX_PITCH / FlxG.sound.music.pitch #end) * char.singDuration * singDurMult && anim.startsWith('sing') && !anim.endsWith('miss'))
			char.dance();
	}

	public function doTwist()
	{
		twistShit = twistAmount * camTwistIntensity * (!twisted ? 1 : -1);
		twisted = !twisted;

		for (i in [camHUD, camGame])
		{
			FlxTween.cancelTweensOf(i);
			i.angle = twistShit;
			FlxTween.tween(i, {angle: 0}, 45 / Conductor.bpm * gfSpeed / playbackRate, {ease: FlxEase.circOut});
		}
	}

	var usingBopIntervalEvent = false;
	override function sectionHit()
	{
		super.sectionHit();

		if (SONG.notes[curSection] != null)
		{
			if (generatedMusic && !endingSong && !isCameraOnForcedPos)
			{
				moveCameraSection();
			}

			if (ClientPrefs.timeBarStyle == 'Leather Engine') timeBar.color = SONG.notes[curSection].mustHitSection ? FlxColor.fromRGB(boyfriend.healthColorArray[0], boyfriend.healthColorArray[1], boyfriend.healthColorArray[2]) : FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]);

			if (SONG.notes[curSection].changeBPM)
			{
				Conductor.changeBPM(SONG.notes[curSection].bpm);
				SustainSplash.startCrochet = Conductor.stepCrochet;
				SustainSplash.frameRate = Math.floor(24 / 100 * Conductor.bpm);
				setOnLuas('curBpm', Conductor.bpm);
				setOnLuas('crochet', Conductor.crochet);
				setOnLuas('stepCrochet', Conductor.stepCrochet);
				if (Conductor.bpm >= 500) singDurMult = gfSpeed;
				else singDurMult = 1;
			}
			setOnLuas('mustHitSection', SONG.notes[curSection].mustHitSection);
			setOnLuas('altAnim', SONG.notes[curSection].altAnim);
			setOnLuas('gfSection', SONG.notes[curSection].gfSection);
			if (camZooming && !endingSong && !startingSong && camHUD.zoom < 1.35 && !usingBopIntervalEvent && ClientPrefs.camZooms)
			{
				camBopFactor += 0.015 * camBopIntensity;
				camHUD.zoom += 0.03 * camBopIntensity;
			}
		}

		setOnLuas('curSection', curSection);
		callOnLuas('onSectionHit');
	}

	public function bopIcons(?bopBF:Bool = false)
	{
		switch(ClientPrefs.iconBounceType) {
			case 'Dave and Bambi':
				final funny:Float = Math.max(Math.min(healthBar.value,(maxHealth*0.95)),0.1);

				//health icon bounce but epic
				if (!opponentChart)
				{
					iconP1.setGraphicSize(Std.int(iconP1.width + (50 * (funny + 0.1))),Std.int(iconP1.height - (25 * funny)));
					iconP2.setGraphicSize(Std.int(iconP2.width + (50 * ((2 - funny) + 0.1))),Std.int(iconP2.height - (25 * ((2 - funny) + 0.1))));
				} else {
					iconP2.setGraphicSize(Std.int(iconP2.width + (50 * funny)),Std.int(iconP2.height - (25 * funny)));
					iconP1.setGraphicSize(Std.int(iconP1.width + (50 * ((2 - funny) + 0.1))),Std.int(iconP1.height - (25 * ((2 - funny) + 0.1))));
				}
				iconSizeResetTime = 0.8;

			case 'Old Psych':
				for (i in [iconP1, iconP2])
					i.setGraphicSize(Std.int(i.width + 30));

			case 'Strident Crisis':
				final funny:Float = (healthBar.percent * 0.01) + 0.01;

				//health icon bounce but epic
				iconP1.setGraphicSize(Std.int(iconP1.width + (50 * (2 + funny))),Std.int(iconP2.height - (25 * (2 + funny))));
				iconP2.setGraphicSize(Std.int(iconP2.width + (50 * (2 - funny))),Std.int(iconP2.height - (25 * (2 - funny))));

				FlxTween.angle(iconP1, -15, 0, Conductor.crochet / 1300 * gfSpeed, {ease: FlxEase.quadOut});
				FlxTween.angle(iconP2, 15, 0, Conductor.crochet / 1300 * gfSpeed, {ease: FlxEase.quadOut});

				for (i in [iconP1, iconP2]) {
					i.scale.set(1.1, 0.8);

					FlxTween.tween(i, {'scale.x': 1, 'scale.y': 1}, Conductor.crochet / 1250 * gfSpeed / playbackRate, {ease: FlxEase.quadOut});
				}
				iconSizeResetTime = 0.5;

			case 'Plank Engine':
				for (i in [iconP1, iconP2]) {
					i.scale.set(1.3, 0.75);
					FlxTween.cancelTweensOf(i);
					FlxTween.tween(i, {"scale.x": 1, "scale.y": 1}, Conductor.crochet / 1000 / playbackRate, {ease: FlxEase.backOut});
				}
				if (curBeat % 4 == 0) {
					iconP1.offset.x = 10;
					iconP2.offset.x = -10;
					iconP1.angle = -15;
					iconP2.angle = 15;
					for (i in [iconP1, iconP2])
						FlxTween.tween(i, {"offset.x": 0, angle: 0}, Conductor.crochet / 1000 / playbackRate, {ease: FlxEase.expoOut});
				}
			case 'New Psych':
				for (i in [iconP1, iconP2])
					i.scale.set(1.2, 1.2);

			case 'Golden Apple':
				curBeat % (gfSpeed * 2) == 0 * playbackRate ? {
					iconP1.scale.set(1.1, 0.8);
					iconP2.scale.set(1.1, 1.3);

					FlxTween.angle(iconP1, -15, 0, Conductor.crochet / 1300 / playbackRate * gfSpeed, {ease: FlxEase.quadOut});
					FlxTween.angle(iconP2, 15, 0, Conductor.crochet / 1300 / playbackRate * gfSpeed, {ease: FlxEase.quadOut});
				} : {
					iconP1.scale.set(1.1, 1.3);
					iconP2.scale.set(1.1, 0.8);

					FlxTween.angle(iconP2, -15, 0, Conductor.crochet / 1300 / playbackRate * gfSpeed, {ease: FlxEase.quadOut});
					FlxTween.angle(iconP1, 15, 0, Conductor.crochet / 1300 / playbackRate * gfSpeed, {ease: FlxEase.quadOut});
				}

				for (i in [iconP1, iconP2])
					FlxTween.tween(i, {'scale.x': 1, 'scale.y': 1}, Conductor.crochet / 1250 / playbackRate * gfSpeed, {ease: FlxEase.quadOut});

			case 'VS Steve':
				curBeat % (gfSpeed * 2) == 0 ?
				{
					iconP1.scale.set(1.1, 0.8);
					iconP2.scale.set(1.1, 1.3);
				} : {
					iconP1.scale.set(1.1, 1.3);
					iconP2.scale.set(1.1, 0.8);
					FlxTween.angle(iconP1, -15, 0, Conductor.crochet / 1300 * gfSpeed / playbackRate, {ease: FlxEase.quadOut});
					FlxTween.angle(iconP2, 15, 0, Conductor.crochet / 1300 * gfSpeed / playbackRate, {ease: FlxEase.quadOut});

				}

				for (i in [iconP1, iconP2])
					FlxTween.tween(i, {'scale.x': 1, 'scale.y': 1}, Conductor.crochet / 1250 / playbackRate * gfSpeed, {ease: FlxEase.quadOut});
		}
		iconP1.updateHitbox();
		iconP2.updateHitbox();
	}

	#if LUA_ALLOWED
	public function startLuasOnFolder(luaFile:String)
	{
		for (script in luaArray)
		{
			if(script.scriptName == luaFile) return false;
		}

		#if MODS_ALLOWED
		var luaToLoad:String = Paths.modFolders(luaFile);
		if(FileSystem.exists(luaToLoad))
		{
			new FunkinLua(luaToLoad);
			return true;
		}
		else
		{
			luaToLoad = Paths.getPreloadPath(luaFile);
			if(FileSystem.exists(luaToLoad))
			{
				new FunkinLua(luaToLoad);
				return true;
			}
		}
		#elseif sys
		var luaToLoad:String = Paths.getPreloadPath(luaFile);
		if(OpenFlAssets.exists(luaToLoad))
		{
			new FunkinLua(luaToLoad);
			return true;
		}
		#end
		return false;
	}
	#end

	// Index of a note inside its group, only needed by Lua callbacks. members.indexOf() scans the whole group, so with
	// thousands of notes doing it on every hit/spawn is O(n^2); skip it when no Lua script can receive the value.
	private inline function luaNoteIndex(note:Note):Int
	{
		#if LUA_ALLOWED
		if (luaArray.length == 0) return -1;
		return (note.isSustainNote ? sustainNotes : notes).members.indexOf(note);
		#else
		return -1;
		#end
	}

	public function callOnLuas(event:String, args:Array<Dynamic> = null, ignoreStops = true, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal = FunkinLua.Function_Continue;
		#if LUA_ALLOWED
		if (luaArray.length == 0) return returnVal; // no scripts: skip allocating the empty exclusion arrays
		if(args == null) args = [];
		if(exclusions == null) exclusions = [];
		if(excludeValues == null) excludeValues = [];

		for (script in luaArray) {
			if(exclusions.contains(script.scriptName))
				continue;

			final myValue = script.call(event, args);
			if(myValue == FunkinLua.Function_StopLua && !ignoreStops)
				break;

			if(myValue != null && myValue != FunkinLua.Function_Continue) {
				returnVal = myValue;
			}
		}
		#end
		return returnVal;
	}

	public function setOnLuas(variable:String, arg:Dynamic) {
		#if LUA_ALLOWED
		for (i in 0...luaArray.length) {
			luaArray[i].set(variable, arg);
		}
		#end
	}

	function StrumPlayAnim(isDad:Bool, id:Int, time:Float) {
		var spr:StrumNote = isDad ? opponentStrums.members[id] : playerStrums.members[id];

		if(spr != null) {
			spr.playAnim('confirm', true);
			spr.resetAnim = time;
		}
	}

	public var ratingName:String = '?';
	public var ratingString:String;
	public var ratingPercent:Float;
	public var ratingFC:String;
	public function RecalculateRating(badHit:Bool = false) {
		setOnLuas('score', songScore);
		setOnLuas('misses', songMisses);
		setOnLuas('hits', songHits);
		setOnLuas('combo', combo);
		if (badHit) missRecalcsPerFrame += 1;

		final ret:Dynamic = callOnLuas('onRecalculateRating');
		if(ret != FunkinLua.Function_Stop)
		{
			if(totalPlayed < 1) //Prevent divide by 0
				ratingName = '?';
			else
			{
				// Rating Percent
				ratingPercent = Math.min(1, Math.max(0, totalNotesHit / totalPlayed));

			if (Math.isNaN(ratingPercent))
				ratingString = '?';

				// Rating Name

				if (ratingStuff.length <= 0) {
					ratingName = 'Error!';
				}
				else {
					if(ratingPercent >= 1)
					{
						ratingName = ratingStuff[ratingStuff.length-1][0]; //Uses last string
					}
					else
					{
						for (i in 0...ratingStuff.length-1)
						{
							if(ratingPercent < ratingStuff[i][1])
							{
								ratingName = ratingStuff[i][0];
								break;
							}
						}
					}
				}
			}

			/**
			 * - Rating FC and other stuff -
			 *
			 * > Now with better evaluation instead of using regular spaghetti code
			 *
			 * # @Equinoxtic was here, hi :3
			 */

			// Evaluate in the same priority order as the former reverse-scanned
			// condition array, without allocating a fresh Bool array for each hit.
			ratingFC = "";
			if (songMisses >= 1000) ratingFC = fcStrings[9];
			else if (songMisses >= 100) ratingFC = fcStrings[8];
			else if (songMisses >= 10) ratingFC = fcStrings[7];
			else if (songMisses > 0) ratingFC = fcStrings[6];
			else if (shits > 0) ratingFC = fcStrings[5];
			else if (bads > 0) ratingFC = fcStrings[4];
			else if (goods > 0) ratingFC = fcStrings[3];
			else if (sicks > 0) ratingFC = fcStrings[2];
			else if (perfects > 0) ratingFC = fcStrings[1];
			else if (totalPlayed == 0) ratingFC = fcStrings[0];

			// basically same stuff, doesn't update every frame but it also means no memory leaks during botplay
			if (scoreTxt != null)
				updateScore(badHit);
		}

		setOnLuas('rating', ratingPercent);
		setOnLuas('ratingName', ratingName);
		setOnLuas('ratingFC', ratingFC);
	}

	#if ACHIEVEMENTS_ALLOWED
	private function checkForAchievement(achievesToCheck:Array<String> = null)
	{
		if(chartingMode || trollingMode) return;

		var usedPractice:Bool = (practiceMode || cpuControlled);
		if(cpuControlled) return;

		for (name in achievesToCheck) {
			if(!Achievements.exists(name)) continue;

			var unlock:Bool = false;
			if (name != WeekData.getWeekFileName() + '_nomiss') // common achievements
			{
				switch(name)
				{
					case 'ur_bad':
						unlock = (ratingPercent < 0.2 && !practiceMode);

					case 'ur_good':
						unlock = (ratingPercent >= 1 && !usedPractice);

					case 'oversinging':
						unlock = (boyfriend.holdTimer >= 10 && !usedPractice);

					case 'hype':
						unlock = (!boyfriendIdled && !usedPractice);

					case 'two_keys':
						unlock = (!usedPractice && keysPressed.length <= 2);

					case 'toastie':
						unlock = (!ClientPrefs.cacheOnGPU && !ClientPrefs.shaders && ClientPrefs.lowQuality && !ClientPrefs.globalAntialiasing);

					case 'debugger':
						unlock = (songName == 'test' && !usedPractice);
				}
			}
			else // any FC achievements, name should be "weekFileName_nomiss", e.g: "week3_nomiss";
			{
				if(isStoryMode && campaignMisses + songMisses < 1 && CoolUtil.currentDifficulty.toUpperCase() == 'HARD'
					&& storyPlaylist.length <= 1 && !changedDifficulty && !usedPractice)
					unlock = true;
			}

			if(unlock) Achievements.unlock(name);
		}
	}
	#end

	var curLight:Int = -1;
	var curLightEvent:Int = -1;

	public static var process:Process;
	var ffmpegExists:Bool = false;

	private function initRender(renderPath:String = "assets/gameRenders/", ?prefixName:String = null):Void
	{
		#if windows
		if (!FileSystem.exists('ffmpeg.exe'))
		{
			trace("\"FFmpeg\" not found! (Is it in the same folder as JSEngine?)");
			return;
		}
		#end
		// Maybe check if it isn't an directory?
		if (prefixName == null)
				prefixName = Paths.formatToSongPath(SONG.song);
		else if (prefixName.startsWith('/'))
				prefixName = prefixName.substr(1);

		// TODO: make sure this *absolutely* checks if you input an proper path
		if (!renderPath.endsWith('/'))
				renderPath = haxe.io.Path.addTrailingSlash(renderPath);

		if(!FileSystem.exists(renderPath)) { //In case you delete the render folder/it doesn't exist
			trace ('$renderPath folder not found! Creating the $renderPath folder...');
      FileSystem.createDirectory(renderPath);
    }
		else if (!FileSystem.isDirectory(renderPath)){
				FileSystem.deleteFile(renderPath);
				FileSystem.createDirectory(renderPath);
		}

		ffmpegExists = true;

		var fileName = '$renderPath$prefixName';
		if(FileSystem.exists(fileName + '.mp4')) {
			trace ('Duplicate video found! Adding anti-dupe...');
      fileName += '-' + DateUtils.cleanedDate;
    }

		try{
			process = new Process('ffmpeg', ['-v', 'quiet', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', lime.app.Application.current.window.width + 'x' + lime.app.Application.current.window.height, '-r', Std.string(targetFPS), '-i', '-', '-c:v', ClientPrefs.vidEncoder, '-b', Std.string(ClientPrefs.renderBitrate * 1000000), fileName + '.mp4']);
			FlxG.autoPause = false;
		}catch(e:Dynamic){
			trace("Error initializing FFmpeg process: " + e);
			process = null;
		}
	}

	var img = null;
	var bytes = null;
	private function pipeFrame():Void
	{
		if (!ffmpegExists || process == null)
		return;

		img = lime.app.Application.current.window.readPixels(new lime.math.Rectangle(FlxG.scaleMode.offset.x, FlxG.scaleMode.offset.y, FlxG.scaleMode.gameSize.x, FlxG.scaleMode.gameSize.y));
		bytes = img.getPixels(new lime.math.Rectangle(0, 0, img.width, img.height));
		process.stdin.writeBytes(bytes, 0, bytes.length);
	}

	public static function stopRender():Void
	{
		if (!ClientPrefs.ffmpegMode || process == null)
			return;

		process?.stdin?.close();

		process?.close();
		process?.kill();

		FlxG.autoPause = ClientPrefs.autoPause;
	}
}


