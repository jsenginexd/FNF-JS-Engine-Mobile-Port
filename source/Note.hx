package;

import backend.NoteTypesConfig;
import play.objects.SustainSplash;
import shaders.RGBPalette.RGBShaderReference;
import shaders.RGBPalette;

typedef EventNote = {
	strumTime:Float,
	event:String,
	value1:String,
	value2:String
}

@:structInit class PreloadedChartNote {
	public var strumTime:Float = 0;
	public var noteData:Int = 0;
	public var mustPress:Bool = false;
	public var oppNote:Bool = false;
	public var noteType:String = "";
	public var animSuffix:String = "";
	public var noteskin:Null<String> = null;
	public var texture:Null<String> = null;
	public var noAnimation:Bool = false;
	public var noMissAnimation:Bool = false;
	public var gfNote:Bool = false;
	public var isSustainNote:Bool = false;
	public var isSustainEnd:Bool = false;
	public var sustainLength:Float = 0;
	public var parentST:Float = 0;
	public var parentSL:Float = 0;
	public var hitHealth:Float = 0;
	public var missHealth:Float = 0;
	public var hitCausesMiss:Bool = false;
	public var wasHit:Bool = false;
	public var multSpeed:Float = 1;
	public var multAlpha:Float = 1;
	public var noteDensity:Float = 1;
	public var ignoreNote:Bool = false;
	public var blockHit:Bool = false;
	public var lowPriority:Bool = false;

	public function dispose() {
		// will be cleared by the GC later
		for (field in Reflect.fields(this)) {
			Reflect.setField(this, field, null);
		}
	}
}


typedef NoteSplashData = {
	disabled:Bool,
	texture:String,
	useGlobalShader:Bool, //breaks r/g/b/a but makes it copy default colors for your custom note
	useRGBShader:Bool,
	antialiasing:Bool,
	r:FlxColor,
	g:FlxColor,
	b:FlxColor,
	a:Float
}

/**
 * The note object used as a data structure to spawn and manage notes during gameplay.
 *
 * If you want to make a custom note type, you should search for: "function set_noteType"
**/

class Note extends FlxSprite
{
	public var extraData:Map<String, Dynamic> = new Map<String, Dynamic>();

	public var parentST:Float = 0;
	public var parentSL:Float = 0;
	public var strumTime:Float = 0;
	public var mustPress:Bool = false;
	public var doOppStuff:Bool = false;
	public var noteData:Int = 0;
	public var canBeHit:Bool = false;
	public var tooLate:Bool = false;
	public var wasGoodHit:Bool = false;
	public var inKillQueue:Bool = false; // already waiting in PlayState.killNotes
	public var countsTowardLimit:Bool = false; // included in PlayState.limitNC
	// Pool bookkeeping: avoid scanning the entire FlxTypedGroup on each spawn.
	public var inNoteGroup:Bool = false;
	public var inFreeNotePool:Bool = false;
	// Index in PlayState's compact live-note list; -1 means not currently active.
	public var activeListIndex:Int = -1;
	public var ignoreNote:Bool = false;
	public var hitByOpponent:Bool = false; //For Opponent notes

	public var blockHit:Bool = false; // only works for player

	public var noteDensity:Float = 1;

	public var sustainLength:Float = 0;
	public var isSustainNote:Bool = false;
	public var isSustainEnd:Bool = false;
	public var noteType(default, set):String = null;

	public var eventName:String = '';
	public var eventLength:Int = 0;
	public var eventVal1:String = '';
	public var eventVal2:String = '';

	public var rgbShader:RGBShaderReference;
	public static var globalRgbShaders:Array<RGBPalette> = [];
	public var inEditor:Bool = Type.getClassName(Type.getClass(FlxG.state)) == 'editors.ChartingState';

	public var animSuffix:String = '';
	public var gfNote:Bool = false;
	public var earlyHitMult:Float = 0.5;
	public var lateHitMult:Float = 1;
	public var lowPriority:Bool = false;

	public static final SUSTAIN_SIZE:Int = 44;
	// Tiny overlap between adjacent sustain body pieces hides atlas/filtering seams
	// without turning the hold into one solid bar or changing chart timing.
	public static final SUSTAIN_TEXTURE_OVERLAP:Float = mobile.MobileOptimization.SUSTAIN_TEXTURE_OVERLAP;
	public static final swagWidth:Float = 160 * 0.7;

	public static final colArray:Array<String> = ['purple', 'blue', 'green', 'red'];
	public static var defaultNoteSkin(default, never):String = 'noteskins/NOTE_assets';

	public var noteSplashData:NoteSplashData = {
		disabled: false,
		texture: null,
		antialiasing: !PlayState.isPixelStage,
		useGlobalShader: false,
		useRGBShader: (PlayState.SONG != null) ? (!PlayState.SONG.disableNoteRGB) : true,
		r: -1,
		g: -1,
		b: -1,
		a: 1
	};
	public var noteHoldSplash:SustainSplash;

	// Lua shit
	public var noteSplashDisabled:Bool = false;

	public var offsetX:Float = 0;
	public var offsetY:Float = 0;
	public var offsetAngle:Float = 0;
	public var multAlpha:Float = 1;
	public var multSpeed:Float = 1;

	public var copyX:Bool = true;
	public var copyY:Bool = true;
	public var copyAngle:Bool = true;
	public var copyAlpha:Bool = true;
	public var copyScaleX:Bool = true;
	public var copyScaleY:Bool = true;

	public var hitHealth:Float = 0.023;
	public var missHealth:Float = 0.0475;
	public var rating:String = 'unknown';
	public var ratingMod:Float = 0; //9 = unknown, 0.25 = shit, 0.5 = bad, 0.75 = good, 1 = sick
	public var ratingDisabled:Bool = false;

	public var texture(default, set):String = null;

	public var sustainScale:Float = 1.0;

	public var noAnimation:Bool = false;
	public var noMissAnimation:Bool = false;
	public var hitCausesMiss:Bool = false;
	public var distance:Float = 2000; //plan on doing scroll directions soon -bb

	// Sustain notes keep the same hitbox dimensions for many frames. Avoid rebuilding
	// the Flixel hitbox unless the scale or current animation frame actually changes.
	private var hitboxCacheValid:Bool = false;
	private var hitboxScaleX:Float = 0;
	private var hitboxScaleY:Float = 0;
	private var hitboxFrameWidth:Float = 0;
	private var hitboxFrameHeight:Float = 0;

	// Sustain animations usually remain unchanged for hundreds of frames.
	// Cache the current animation object so we do not run endsWith() for every note every frame.
	private var cachedSustainAnim:Dynamic = null;
	private var cachedSustainIsEnd:Bool = false;

	// Sustain geometry is constant for most frames. Cache its scale until one of
	// the inputs changes (BPM, scroll speed, skin scale, pixel mode, or end cap).
	private var sustainScaleCacheValid:Bool = false;
	private var sustainScaleCacheStepCrochet:Float = 0;
	private var sustainScaleCacheSongSpeed:Float = 0;
	private var sustainScaleCacheMultSpeed:Float = 0;
	private var sustainScaleCacheNoteScale:Float = 0;
	private var sustainScaleCachePixelZoom:Float = 0;
	private var sustainScaleCachePixelStage:Bool = false;
	private var sustainScaleCacheIsEnd:Bool = false;
	private var cachedSustainScaleY:Float = 1;

	// The distance multiplier changes rarely; cache it instead of rebuilding
	// 0.45 * songSpeed * multSpeed for every note on every gameplay frame.
	private var noteDistanceCacheValid:Bool = false;
	private var noteDistanceCacheSongSpeed:Float = 0;
	private var noteDistanceCacheMultSpeed:Float = 0;
	private var noteDistanceCacheFactor:Float = 0;

	// Cache only hit-window multiplications. Keep the original comparison
	// expressions and operation order exactly to preserve floating-point edges.
	private var hitWindowCacheValid:Bool = false;
	private var hitWindowCacheSafeZone:Float = 0;
	private var hitWindowCacheLateMult:Float = 0;
	private var hitWindowCacheEarlyMult:Float = 0;
	private var cachedLateHitWindow:Float = 0;
	private var cachedEarlyHitWindow:Float = 0;

	// Cache the last clipping rectangle. Most sustain notes are not crossing a receptor,
	// so repeatedly clipping an unchanged full frame is wasted CPU work.
	private var clipCacheValid:Bool = false;
	private var clipCacheFrame:Dynamic = null;
	private var clipCacheX:Float = 0;
	private var clipCacheY:Float = 0;
	private var clipCacheWidth:Float = 0;
	private var clipCacheHeight:Float = 0;

	private inline function getCachedNoteDistance(songPosition:Float, songSpeed:Float, downScroll:Bool, cacheDistance:Bool):Float
	{
		if (!cacheDistance)
		{
			final uncached:Float = 0.45 * (songPosition - strumTime) * songSpeed * multSpeed;
			return downScroll ? uncached : -uncached;
		}
		if (!noteDistanceCacheValid || noteDistanceCacheSongSpeed != songSpeed ||
			noteDistanceCacheMultSpeed != multSpeed)
		{
			noteDistanceCacheSongSpeed = songSpeed;
			noteDistanceCacheMultSpeed = multSpeed;
			noteDistanceCacheFactor = 0.45 * songSpeed * multSpeed;
			noteDistanceCacheValid = true;
		}

		final result:Float = (songPosition - strumTime) * noteDistanceCacheFactor;
		return downScroll ? result : -result;
	}

	private inline function updateHitboxIfNeeded():Void
	{
		if (!ClientPrefs.cacheSustainHitbox || !hitboxCacheValid || hitboxScaleX != scale.x || hitboxScaleY != scale.y ||
			hitboxFrameWidth != frameWidth || hitboxFrameHeight != frameHeight)
		{
			updateHitbox();
			hitboxScaleX = scale.x;
			hitboxScaleY = scale.y;
			hitboxFrameWidth = frameWidth;
			hitboxFrameHeight = frameHeight;
			hitboxCacheValid = true;
		}
	}

	public var hitsoundDisabled:Bool = false;

	public var pixelNote:Bool = false;
	public var useRGBShader(default, set):Bool = true;

	private function set_useRGBShader(value:Bool):Bool {
		if (useRGBShader != value)
		{
			useRGBShader = value;
			if (rgbShader != null) rgbShader.enabled = value;
		}
		return value;
	}

	var changeSize:Bool = false;

	private function set_texture(value:String):String {
		if (value.length == 0) value = Paths.defaultSkin;
		#if mobile
		// Mod charts may name a pixel-only skin. If its full-resolution atlas is
		// absent, fall back to the shared smooth atlas instead of loading null.
		if (!pixelNote && !Paths.fileExists('images/$value.png', IMAGE)) value = Paths.defaultSkin;
		#end
		if (!pixelNote && texture != value)
		{
			changeSize = false;
			if (!Paths.noteSkinFramesMap.exists(value)) Paths.initNote(value);
			if (frames != @:privateAccess Paths.noteSkinFramesMap.get(value)) frames = @:privateAccess Paths.noteSkinFramesMap.get(value);
			if (animation != @:privateAccess Paths.noteSkinAnimsMap.get(value)) animation.copyFrom(@:privateAccess Paths.noteSkinAnimsMap.get(value));

			mobile.MobileOptimization.applyNoteSmoothing(this, pixelNote);

			if (!changeSize)
			{
				changeSize = true;
				setGraphicSize(Std.int(width * mobile.MobileOptimization.noteDisplayScale(0.7)));
				updateHitbox();
			}
			offsetX = 0;
		}
		else if (!pixelNote) return value;
		else if (pixelNote) reloadNote(value);
		texture = value;
		return value;
	}

	var noteColor:Array<FlxColor>;

	private inline function setNoteRgbValues(red:FlxColor, green:FlxColor, blue:FlxColor):Void
	{
		if (rgbShader == null) return;
		if (!ClientPrefs.skipUnchangedNoteRgbWrites || rgbShader.r != red) rgbShader.r = red;
		if (!ClientPrefs.skipUnchangedNoteRgbWrites || rgbShader.g != green) rgbShader.g = green;
		if (!ClientPrefs.skipUnchangedNoteRgbWrites || rgbShader.b != blue) rgbShader.b = blue;
	}

	public function defaultRGB()
	{
		noteColor = !pixelNote ? ClientPrefs.arrowRGB[noteData] : ClientPrefs.arrowRGBPixel[noteData];

		if (noteColor != null && noteData > -1 && noteData <= noteColor.length)
			setNoteRgbValues(noteColor[0], noteColor[1], noteColor[2]);
	}

	private function set_noteType(value:String):String {
		noteSplashData.texture = PlayState.SONG != null ? PlayState.SONG.splashSkin : 'noteSplashes';
		if (ClientPrefs.noteColorStyle == 'Normal' && rgbShader != null && useRGBShader) defaultRGB();

		if(noteData > -1 && noteType != value) {
			if (value != null && value.length > 1) NoteTypesConfig.applyNoteTypeData(this, value);
			noteType = value;
		}
		return value;
	}

	public function toJson(){
		return Json.stringify({
			type:"Note",
			strumTime:strumTime,
			noteData:noteData,
			noteType:noteType,
			mustPress:mustPress
		});
	}
	public override function toString(){
		return Std.string({
			type:"Note",
			strumTime:strumTime,
			noteData:noteData,
			noteType:noteType,
			mustPress:mustPress
		});
	}

	public function new(?newStrumTime:Float, ?newNoteData:Int)
	{
		super();

		pixelNote = mobile.MobileOptimization.usePixelNoteSkin(PlayState.isPixelStage);

		if (!Math.isNaN(newNoteData) && pixelNote) noteData = newNoteData;
		if (!Math.isNaN(newStrumTime)) strumTime = newStrumTime;

		y -= 2000;
		mobile.MobileOptimization.applyNoteSmoothing(this, pixelNote);

		if(noteData > -1) {
			if (ClientPrefs.showNotes) texture = Paths.defaultSkin;

			if (ClientPrefs.enableColorShader)
			{
				try{ rgbShader = new RGBShaderReference(this, initializeGlobalRGBShader(noteData, this)); }
				catch(e) {};
				if(PlayState.SONG != null && PlayState.SONG.disableNoteRGB) useRGBShader = false;
			}
			else useRGBShader = false;
		}
	}

	public static function initializeGlobalRGBShader(noteData:Int = 0, ?note:Note = null)
	{
		if (note == null)
		{
			if(globalRgbShaders[noteData] == null)
			{
				var newRGB:RGBPalette = new RGBPalette();
				globalRgbShaders[noteData] = newRGB;

				final usePixelColors:Bool = note != null ? note.pixelNote : mobile.MobileOptimization.usePixelNoteSkin(PlayState.isPixelStage);
				var arr:Array<FlxColor> = ClientPrefs.noteColorStyle != 'Quant-Based' ? (usePixelColors ? ClientPrefs.arrowRGBPixel[noteData] : ClientPrefs.arrowRGB[noteData]) : ClientPrefs.quantRGB[noteData];
				if (arr != null && noteData > -1 && noteData <= arr.length)
				{
					newRGB.r = arr[0];
					newRGB.g = arr[1];
					newRGB.b = arr[2];
				}
			}
			return globalRgbShaders[noteData];
		}
		else switch(ClientPrefs.noteColorStyle)
		{
			case 'Quant-Based':
			if(globalRgbShaders[0] == null)
			{
				var newRGB:RGBPalette = new RGBPalette();
				globalRgbShaders[0] = newRGB;

				var arr:Array<FlxColor> = (!note.pixelNote) ? ClientPrefs.arrowRGB[3] : ClientPrefs.arrowRGBPixel[3];
				if (noteData > -1)
				{
					newRGB.r = arr[0];
					newRGB.g = arr[1];
					newRGB.b = arr[2];
				}
			}
			return globalRgbShaders[0];
			case 'Grayscale', 'Rainbow', 'Char-Based':
			if(globalRgbShaders[0] == null)
			{
				var newRGB:RGBPalette = new RGBPalette();
				globalRgbShaders[0] = newRGB;

				if (noteData > -1)
				{
					newRGB.r = 0xFFA0A0A0;
					newRGB.g = FlxColor.WHITE;
					newRGB.b = 0xFF424242;
				}
			}
			return globalRgbShaders[0];
			default:
			if(globalRgbShaders[noteData] == null)
			{
				var newRGB:RGBPalette = new RGBPalette();
				globalRgbShaders[noteData] = newRGB;

				var arr:Array<FlxColor> = (!note.pixelNote) ? ClientPrefs.arrowRGB[noteData] : ClientPrefs.arrowRGBPixel[noteData];
				if (noteData > -1 && noteData <= arr.length)
				{
					newRGB.r = arr[0];
					newRGB.g = arr[1];
					newRGB.b = arr[2];
				}
			}
			return globalRgbShaders[noteData];
		}
	}

	var _lastNoteOffX:Float = 0;
	static var _lastValidChecked:String; //optimization
	public var originalHeight:Float = 6;
	private function reloadNote(?texture:String = '', ?postfix:String = '') {
		if(texture == null) texture = '';
		if(postfix == null) postfix = '';

		var skin:String = texture + postfix;
		if(texture.length < 1) {
			skin = PlayState.SONG != null ? PlayState.SONG.arrowSkin : null;
			if(skin == null || skin.length < 1)
				skin = defaultNoteSkin + postfix;
		}

		var animName:String = null;
		if(animation.curAnim != null) {
			animName = animation.curAnim.name;
		}

		var skinPixel:String = skin;
		var lastScaleY:Float = scale.y;
		var skinPostfix:String = getNoteSkinPostfix();
		var customSkin:String = skin + skinPostfix;
		var path:String = pixelNote ? 'pixelUI/' : '';
		if(customSkin == _lastValidChecked || Paths.fileExists('images/' + path + customSkin + '.png', IMAGE))
		{
			skin = customSkin;
			_lastValidChecked = customSkin;
		}
		else
		{
			skinPostfix = '';
			#if mobile
			if (pixelNote && !Paths.fileExists('images/pixelUI/' + skinPixel + '.png', IMAGE))
				skinPixel = 'noteskins/NOTE_assets';
			#end
		}

		if(pixelNote) {
			if(isSustainNote) {
				var graphic = Paths.image('pixelUI/' + skinPixel + 'ENDS' + skinPostfix);
				loadGraphic(graphic, true, Math.floor(graphic.width / 4), Math.floor(graphic.height / 2));
				originalHeight = graphic.height / 2;
			} else {
				var graphic = Paths.image('pixelUI/' + skinPixel + skinPostfix);
				loadGraphic(graphic, true, Math.floor(graphic.width / 4), Math.floor(graphic.height / 5));
			}
			if (isSustainNote)
				setGraphicSize(Std.int(width * PlayState.daPixelZoom));
			else
				mobile.MobileOptimization.setCompactPixelNoteSize(this, PlayState.daPixelZoom);
			if(isSustainNote)
			{
				animation.add(colArray[noteData] + 'holdend', [noteData + 4], 24, true);
				animation.add(colArray[noteData] + 'hold', [noteData], 24, true);
			} else animation.add(colArray[noteData] + 'Scroll', [noteData + 4], 24, true);
			antialiasing = false;

			if(isSustainNote) {
				offsetX += _lastNoteOffX;
				_lastNoteOffX = (width - 7) * (PlayState.daPixelZoom / 2);
				offsetX -= _lastNoteOffX;
			}
		} else {
			frames = Paths.getSparrowAtlas(skin);
			animation.addByPrefix(colArray[noteData] + 'Scroll', colArray[noteData] + '0');
			if (isSustainNote)
			{
				animation.addByPrefix('purpleholdend', 'pruple end hold'); // ?????
				animation.addByPrefix(colArray[noteData] + 'holdend', colArray[noteData] + ' hold end');
				animation.addByPrefix(colArray[noteData] + 'hold', colArray[noteData] + ' hold piece');
			}
			setGraphicSize(Std.int(width * mobile.MobileOptimization.noteDisplayScale(0.7)));
			if(!isSustainNote)
			{
				centerOffsets();
				centerOrigin();
			}
			mobile.MobileOptimization.applyNoteSmoothing(this, pixelNote);
		}
		if(isSustainNote) {
			scale.y = lastScaleY;
		}
		updateHitbox();

		if(animName != null)
			animation.play(animName, true);

		if(inEditor) {
			setGraphicSize(editors.ChartingState.GRID_SIZE, editors.ChartingState.GRID_SIZE);
			updateHitbox();
		}

		// Reapply after frame/animation/size changes: atlas reloads can reset
		// sprite filtering. Keep pixel-art crisp and smooth regular note skins.
		mobile.MobileOptimization.applyNoteSmoothing(this, pixelNote);
	}

	public static function getNoteSkinPostfix()
	{
		var skin:String = '';
		if(ClientPrefs.noteSkin != 'Default')
			skin = '-' + ClientPrefs.noteSkin.trim().toLowerCase().replace(' ', '_');
		return skin;
	}

	override function update(elapsed:Float)
	{
		#if !mobile
		// Non-mobile builds still use the generic group update path during BotPlay.
		// Mobile PlayState dispatches Note.update manually and skips that pass entirely
		// during BotPlay, so repeating these global state checks for every note is redundant.
		if (PlayState.instance != null && FlxG.state == PlayState.instance && PlayState.instance.cpuControlled) return;
		#end

		super.update(elapsed);

		final songPosition:Float = Conductor.songPosition;
		final safeZone:Float = Conductor.safeZoneOffset;
		if (!ClientPrefs.cacheNoteHitWindows || !hitWindowCacheValid || hitWindowCacheSafeZone != safeZone ||
			hitWindowCacheLateMult != lateHitMult || hitWindowCacheEarlyMult != earlyHitMult)
		{
			cachedLateHitWindow = safeZone * lateHitMult;
			cachedEarlyHitWindow = safeZone * earlyHitMult;
			hitWindowCacheSafeZone = safeZone;
			hitWindowCacheLateMult = lateHitMult;
			hitWindowCacheEarlyMult = earlyHitMult;
			hitWindowCacheValid = true;
		}

		if (mustPress)
		{
			// Keep the original expression order; its strict edges are gameplay timing.
			canBeHit = (strumTime > songPosition - cachedLateHitWindow &&
						strumTime < songPosition + cachedEarlyHitWindow);

			if (strumTime < songPosition - safeZone && !wasGoodHit && !ignoreNote)
				tooLate = true;
			else if (tooLate) tooLate = false;
		}
		else
		{
			if (canBeHit) canBeHit = false;

			if (strumTime < songPosition + cachedEarlyHitWindow && strumTime <= songPosition)
				wasGoodHit = true;
		}

		if (tooLate && !inEditor)
		{
			if (alpha > 0.3)
				alpha = 0.3;
		}
	}

	inline public function followStrum(strum:StrumNote, songSpeed:Float = 1):Void
	{
		followStrumAt(strum, songSpeed, Conductor.songPosition, ClientPrefs.downScroll, ClientPrefs.cacheNoteDistance);
	}

	// Hot-path variant for PlayState: callers that already captured frame state
	// avoid repeated global preference reads for every active note.
	inline public function followStrumAt(strum:StrumNote, songSpeed:Float, songPosition:Float, downScroll:Bool, cacheDistance:Bool):Void
	{
		if (isSustainNote)
		{
			if (flipY != strum.downScroll) flipY = strum.downScroll;

			final curAnim = animation == null ? null : animation.curAnim;
			if (cachedSustainAnim != curAnim)
			{
				cachedSustainAnim = curAnim;
				cachedSustainIsEnd = curAnim != null && curAnim.name.endsWith('end');
			}

			final stepCrochet:Float = Conductor.stepCrochet;
			final pixelStage:Bool = pixelNote;
			final pixelZoom:Float = PlayState.daPixelZoom;
			if (!ClientPrefs.cacheSustainScale || !sustainScaleCacheValid || sustainScaleCacheStepCrochet != stepCrochet ||
				sustainScaleCacheSongSpeed != songSpeed || sustainScaleCacheMultSpeed != multSpeed ||
				sustainScaleCacheNoteScale != sustainScale || sustainScaleCachePixelZoom != pixelZoom ||
				sustainScaleCachePixelStage != pixelStage || sustainScaleCacheIsEnd != cachedSustainIsEnd)
			{
				cachedSustainScaleY = mobile.NativeNoteMath.sustainScale(
					stepCrochet, songSpeed, multSpeed, sustainScale,
					pixelStage, SUSTAIN_TEXTURE_OVERLAP, pixelZoom, cachedSustainIsEnd);
				sustainScaleCacheStepCrochet = stepCrochet;
				sustainScaleCacheSongSpeed = songSpeed;
				sustainScaleCacheMultSpeed = multSpeed;
				sustainScaleCacheNoteScale = sustainScale;
				sustainScaleCachePixelZoom = pixelZoom;
				sustainScaleCachePixelStage = pixelStage;
				sustainScaleCacheIsEnd = cachedSustainIsEnd;
				sustainScaleCacheValid = true;
			}
			final sustainScaleY:Float = cachedSustainScaleY;

			// copyScaleX overwrites X below, so do not write a temporary 0.7 value.
			// Avoid dirtying the scale point when the sustain dimensions are unchanged.
			if (copyScaleX)
			{
				if (scale.y != sustainScaleY) scale.y = sustainScaleY;
			}
			else
			{
				final sustainScaleX:Float = pixelNote ? PlayState.daPixelZoom * 0.7 : mobile.MobileOptimization.noteDisplayScale(0.7);
				if (scale.x != sustainScaleX || scale.y != sustainScaleY)
					scale.set(sustainScaleX, sustainScaleY);
			}

			// copyScaleX refreshes the hitbox after applying the receptor scale below.
			// Avoid doing the same hitbox work twice for every sustain note each frame.
			if (!copyScaleX) updateHitboxIfNeeded();
		}

		distance = getCachedNoteDistance(songPosition, songSpeed, downScroll, cacheDistance);

		if (copyAngle)
		{
			final targetAngle:Float = strum.direction - 90 + strum.angle + offsetAngle;
			if (angle != targetAngle) angle = targetAngle;
		}

		if (copyAlpha)
		{
			final targetAlpha:Float = strum.alpha * multAlpha;
			if (alpha != targetAlpha) alpha = targetAlpha;
		}

		if (copyX)
		{
			final targetX:Float = strum.x + offsetX + strum.directionCos * distance;
			if (!ClientPrefs.cacheNoteTransforms || x != targetX) x = targetX;
		}

		if(copyY)
		{
			final targetY:Float = strum.y + offsetY + (!isSustainNote || strum.downScroll ? 0 : 55) + strum.directionSin * distance;
			if (!ClientPrefs.cacheNoteTransforms || y != targetY) y = targetY;
			if(strum.downScroll && isSustainNote)
			{
				if(pixelNote)
				{
					y -= PlayState.daPixelZoom * 9.5;
				}
				y -= (frameHeight * scale.y) - (Note.swagWidth / 2);
			}
		}

		if (copyScaleX)
		{
			final targetScaleX:Float = strum.scale.x;
			if (scale.x != targetScaleX) scale.x = targetScaleX;
			if (isSustainNote) updateHitboxIfNeeded();
		}
		if (copyScaleY && !isSustainNote)
		{
			final targetScaleY:Float = strum.scale.y;
			if (scale.y != targetScaleY) scale.y = targetScaleY;
		}
	}

	public function clipToStrumNote(myStrum:StrumNote)
	{
		if (!isSustainNote || (!mustPress && ignoreNote) ||
			(mustPress && !wasGoodHit && canBeHit)) return;

		final currentFrame:Dynamic = frame;
		if (currentFrame == null) return;
		@:privateAccess if (_frame == null) return;

		final center:Float = myStrum.y + offsetY + Note.swagWidth / 2;
		var clipY:Float = 0;
		var clipWidth:Float = frameWidth;
		var clipHeight:Float = frameHeight;
		var shouldClip:Bool = false;

		if (myStrum.downScroll)
		{
			if (y - offset.y * scale.y + height >= center)
			{
				clipHeight = (center - y) / scale.y;
				clipY = frameHeight - clipHeight;
				shouldClip = true;
			}
		}
		else if (y + offset.y * scale.y <= center)
		{
			clipY = (center - y) / scale.y;
			clipHeight = (height / scale.y) - clipY;
			clipWidth = width / scale.x;
			shouldClip = true;
		}

		// Restore the complete source frame when the sustain no longer needs
		// receptor clipping. Never leave a previous partial clip attached.
		if (!shouldClip)
		{
			if (clipRect != null)
				clipRect = null;
			else
			{
				@:privateAccess _frame = currentFrame.copyTo(_frame);
				dirty = true;
			}
			clipCacheValid = false;
			return;
		}

		if (ClientPrefs.cacheSustainClipping && clipCacheValid && clipCacheFrame == currentFrame &&
			clipCacheX == 0 && clipCacheY == clipY && clipCacheWidth == clipWidth && clipCacheHeight == clipHeight)
			return;

		if (clipRect == null)
			clipRect = FlxRect.get(0, clipY, clipWidth, clipHeight);
		else
		{
			clipRect.x = 0;
			clipRect.y = clipY;
			clipRect.width = clipWidth;
			clipRect.height = clipHeight;
		}

		final swagRect:FlxRect = clipRect;
		@:bypassAccessor clipRect = swagRect;
		@:privateAccess if (_frame != null)
			_frame = currentFrame.clipTo(swagRect, _frame);
		dirty = true;

		clipCacheFrame = currentFrame;
		clipCacheX = 0;
		clipCacheY = clipY;
		clipCacheWidth = clipWidth;
		clipCacheHeight = clipHeight;
		clipCacheValid = true;
	}

	@:noCompletion
	override function set_clipRect(rect:FlxRect):FlxRect {
		clipCacheValid = false;
		@:bypassAccessor clipRect = rect;

		@:privateAccess if (frame != null) {
			if (rect != null && _frame != null)
				_frame = frame.clipTo(rect, _frame);
			else if (_frame != null)
				_frame = frame.copyTo(_frame);
			dirty = true;
		}
		return rect;
	}

	public override function destroy()
	{
		super.destroy();
		_lastValidChecked = '';
	}

	var superCoolColor = null;
	private var rainbowNoteColorCacheValid:Bool = false;
	private var rainbowNoteColorCacheStrumTime:Float = 0;
	private var rainbowNoteColorCachePeriod:Float = 0;
	private var rainbowNoteColorCacheCrochet:Float = 0;
	private var cachedRainbowNoteColor:FlxColor = 0xFFFF0000;
	private var cachedRainbowDarkColor:FlxColor = 0xFF4C0000;
	var arr:Array<Int> = [255, 255, 255];
	var rainbowTime = 0.0;
	public function updateRGBColors()
	{
		if (!useRGBShader) return;

		if (rgbShader == null) rgbShader = new RGBShaderReference(this, initializeGlobalRGBShader(noteData, this));
		else switch(ClientPrefs.noteColorStyle)
		{
			case 'Rainbow':
			rainbowTime = (ClientPrefs.rainbowTime != 0 ? ClientPrefs.rainbowTime * 1000 : Conductor.crochet);
			if (!ClientPrefs.cacheRainbowNoteColors || !rainbowNoteColorCacheValid ||
				rainbowNoteColorCacheStrumTime != strumTime || rainbowNoteColorCachePeriod != rainbowTime ||
				rainbowNoteColorCacheCrochet != Conductor.crochet)
			{
				superCoolColor = new FlxColor(0xFFFF0000);
				superCoolColor.hue = (strumTime / rainbowTime * 360) % 360;
				cachedRainbowNoteColor = superCoolColor;
				cachedRainbowDarkColor = superCoolColor.getDarkened(0.7);
				rainbowNoteColorCacheStrumTime = strumTime;
				rainbowNoteColorCachePeriod = rainbowTime;
				rainbowNoteColorCacheCrochet = Conductor.crochet;
				rainbowNoteColorCacheValid = true;
			}
			setNoteRgbValues(cachedRainbowNoteColor, FlxColor.WHITE, cachedRainbowDarkColor);

			case 'Quant-Based':
			CoolUtil.checkNoteQuant(this, (!isSustainNote ? strumTime : parentST), rgbShader);

			case 'Char-Based':
			if (PlayState.instance != null)
			{
				arr = CoolUtil.getHealthColors(doOppStuff ? PlayState.instance.dad : PlayState.instance.boyfriend);
				if (gfNote) arr = CoolUtil.getHealthColors(PlayState.instance.gf);
				if (noteData > -1)
				{
					final characterColor:FlxColor = FlxColor.fromRGB(arr[0], arr[1], arr[2]);
					setNoteRgbValues(characterColor, FlxColor.WHITE, characterColor.getDarkened(0.7));
				}
			}
			else defaultRGB();

			default:

		}
		if (noteType == 'Hurt Note' && rgbShader != null)
		{
			// note colors
			setNoteRgbValues(0xFF101010, 0xFFFF0000, 0xFF990022);

			// splash data and colors
			noteSplashData.r = 0xFFFF0000;
			noteSplashData.g = 0xFF101010;
			noteSplashData.texture = 'noteSplashes/noteSplashes-electric';
		}
		else if (rgbShader != null)
		{
			noteSplashData.r = -1;
			noteSplashData.g = -1;
			noteSplashData.b = -1;
		}
	}

	// this is used for note recycling
	// or was before I removed the option, now it's just kept for reasons
	var firstOffX = false;
	var shouldCenterOffsets:Bool = true;
	public function setupNoteData(chartNoteData:PreloadedChartNote):Void
	{
		var ns = chartNoteData.noteskin ?? "";
		var tx = chartNoteData.texture ?? "";

		wasGoodHit = hitByOpponent = tooLate = canBeHit = false; // Don't make an update call of this for the note group

		if (ns.length > 0 && ns != texture) {
			texture = 'noteskins/' + ns;
			useRGBShader = false;
		}

		if (tx.length > 0 && tx != texture) {
			texture = tx;
			shouldCenterOffsets = false;
		}

		if (ns.length < 1 && tx.length < 1 && texture != Paths.defaultSkin) {
			texture = Paths.defaultSkin;
			useRGBShader = (ClientPrefs.enableColorShader && PlayState.SONG != null && !PlayState.SONG.disableNoteRGB);
			shouldCenterOffsets = useRGBShader;
		}

		strumTime = chartNoteData.strumTime;
		noteData = chartNoteData.noteData;
		noteType = chartNoteData.noteType;
		animSuffix = chartNoteData.animSuffix;
		noAnimation = noMissAnimation = chartNoteData.noAnimation;
		mustPress = chartNoteData.mustPress;
		doOppStuff = chartNoteData.oppNote;
		gfNote = chartNoteData.gfNote;
		isSustainNote = chartNoteData.isSustainNote;
		isSustainEnd = chartNoteData.isSustainEnd;
		lowPriority = chartNoteData.lowPriority;
		multAlpha = chartNoteData.multAlpha;
		if (isSustainNote) {
			parentST = chartNoteData.parentST;
			parentSL = chartNoteData.parentSL;
		}

		hitHealth = chartNoteData.hitHealth;
		missHealth = chartNoteData.missHealth;
		hitCausesMiss = chartNoteData.hitCausesMiss ?? false;
		ignoreNote = chartNoteData.ignoreNote;
		blockHit = chartNoteData.blockHit;
		multSpeed = chartNoteData.multSpeed;
		noteDensity = chartNoteData.noteDensity;

		if (ClientPrefs.enableColorShader && useRGBShader)
		{
			if (rgbShader == null) rgbShader = new RGBShaderReference(this, initializeGlobalRGBShader(noteData, this));
			updateRGBColors();
		}

		if(!inEditor) strumTime += ClientPrefs.noteOffset;

		if (noteType == 'Hurt Note' && !ClientPrefs.enableColorShader)
		{
			texture = 'HURTNOTE_assets';
			noteSplashData.texture = 'noteSplashes/HURTnoteSplashes';
		}

		if (pixelNote)
		{
			@:privateAccess reloadNote(texture);
			if (isSustainNote && !firstOffX)
			{
				firstOffX = true;
				offsetX += 30;
			}
		}

		if (!changeSize && !pixelNote)
		{
			changeSize = true;
			setGraphicSize(Std.int(width * mobile.MobileOptimization.noteDisplayScale(0.7)));
			updateHitbox();
		}

		if (isSustainNote) {
			offsetX += width / 2;
			copyAngle = false;
			animation.play(colArray[noteData] + (chartNoteData.isSustainEnd ? 'holdend' : 'hold'));
			updateHitbox();
			offsetX -= width / 2;

			if (!pixelNote)
				sustainScale = Note.SUSTAIN_SIZE / frameHeight;

			updateHitbox();
		}
		else {
			animation.play(colArray[noteData] + 'Scroll');
			if (!copyAngle) copyAngle = true;
			offsetX = 0; //Just in case we recycle a sustain note to a regular note
			if (useRGBShader && shouldCenterOffsets)
			{
				centerOffsets();
				centerOrigin();
			}
		}
		angle = 0;

		// the clipRect setter re-clips the frame every time; only pay for it when a previous sustain left a clip behind
		if (clipRect != null) clipRect = null;
		else clipCacheValid = false;
		if (!mustPress)
		{
			visible = ClientPrefs.opponentStrums;
			alpha = ClientPrefs.middleScroll ? ClientPrefs.oppNoteAlpha : 1;
		}
		else
		{
			if (!visible) visible = true;
			if (alpha != 1) alpha = 1; //if (multAlpha != 1) multAlpha = 1;
		}
		if (flipY) flipY = false;
	}
}
