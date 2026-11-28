package;

import shaders.RGBPalette.RGBShaderReference;
import shaders.RGBPalette;

class StrumNote extends FlxSprite
{
	public var rgbShader:RGBShaderReference;
	public var notes_angle:Null<Float> = null;
	public var resetAnim:Float = 0;
	public var noteData:Int = 0;
	public var direction(default, set):Float = 90;//plan on doing scroll directions soon -bb
	public var directionCos:Float = 0;
	public var directionSin:Float = 1;
	private var cachedDirection:Float = 90;
	private var directionCacheValid:Bool = true;
	private var alignedAnimation:Dynamic = null;
	private var alignedFrame:Dynamic = null;

	// Recalculate trigonometry only when a receptor's direction actually changes,
	// rather than checking the cache once for every note that follows this receptor.
	function set_direction(value:Float):Float
	{
		if (!directionCacheValid || cachedDirection != value)
		{
			direction = value;
			cachedDirection = value;
			final radians:Float = value * Math.PI / 180;
			directionCos = Math.cos(radians);
			directionSin = Math.sin(radians);
			directionCacheValid = true;
		}
		return value;
	}

	public var downScroll:Bool = false;//plan on doing scroll directions soon -bb
	public var sustainReduce:Bool = true;

	public var player:Int;
	public var ogNoteskin:String = null;

	public var texture(default, set):String = null;
	private function set_texture(value:String):String {
		if(texture != value) {
			texture = (value != null ? value : "noteskins/NOTE_assets" + Note.getNoteSkinPostfix());
			reloadNote();
		}
		return value;
	}
	public var useRGBShader:Bool = true;

	public function getAngle() {
		return (notes_angle == null ? angle : notes_angle);
	}

	public function new(x:Float, y:Float, leData:Int, player:Int, ?inEditor:Bool = false) {
		// Do not construct a shader reference at all when mobile performance
		// settings disable note RGB. A null shader is safe: all use sites below
		// are guarded by useRGBShader or an explicit null check.
		useRGBShader = ClientPrefs.enableColorShader &&
			(PlayState.SONG == null || !PlayState.SONG.disableNoteRGB);
		if (useRGBShader)
		{
			rgbShader = new RGBShaderReference(this, Note.initializeGlobalRGBShader(leData));
			rgbShader.enabled = false;

			var arr:Array<FlxColor> = ClientPrefs.arrowRGB[leData];
			if(mobile.MobileOptimization.usePixelNoteSkin(PlayState.isPixelStage)) arr = ClientPrefs.arrowRGBPixel[leData];
			if(arr != null && leData <= arr.length)
			{
				@:bypassAccessor
				{
					rgbShader.r = arr[0];
					rgbShader.g = arr[1];
					rgbShader.b = arr[2];
				}
			}
		}
		noteData = leData;
		this.player = player;
		this.noteData = leData;
		super(x, y);

		var skin:String = null;
		if(PlayState.SONG != null && PlayState.SONG.arrowSkin != null && PlayState.SONG.arrowSkin.length > 1) skin = PlayState.SONG.arrowSkin;
		else skin = Note.defaultNoteSkin;

		var customSkin:String = skin + Note.getNoteSkinPostfix();
		#if mobile
		if (mobile.MobileOptimization.usePixelNoteSkin(PlayState.isPixelStage))
			skin = Paths.fileExists('images/pixelUI/$customSkin.png', IMAGE) ? customSkin : 'noteskins/NOTE_assets';
		else
			skin = Paths.fileExists('images/$customSkin.png', IMAGE) ? customSkin : Paths.defaultSkin;
		#else
		if (Paths.fileExists('images/$customSkin.png', IMAGE)) skin = customSkin;
		#end

		texture = skin; //Load texture and anims
		ogNoteskin = skin;

		scrollFactor.set();
	}

	public function reloadNote()
	{
		// Atlas reloads can replace frame geometry; force offset/origin refresh.
		alignedAnimation = null;
		alignedFrame = null;
		var lastAnim:String = null;
		if(animation.curAnim != null) lastAnim = animation.curAnim.name;

		if(mobile.MobileOptimization.usePixelNoteSkin(PlayState.isPixelStage))
		{
			loadGraphic(Paths.image('pixelUI/' + texture));
			width = width / 4;
			height = height / 5;
			loadGraphic(Paths.image('pixelUI/' + texture), true, Math.floor(width), Math.floor(height));

			antialiasing = false;
			mobile.MobileOptimization.setCompactPixelNoteSize(this, PlayState.daPixelZoom);

			animation.add('green', [6]);
			animation.add('red', [7]);
			animation.add('blue', [5]);
			animation.add('purple', [4]);
			switch (Math.abs(noteData) % 4)
			{
				case 0:
					animation.add('static', [0]);
					animation.add('pressed', [4, 8], 12, false);
					animation.add('confirm', [12, 16], 24, false);
				case 1:
					animation.add('static', [1]);
					animation.add('pressed', [5, 9], 12, false);
					animation.add('confirm', [13, 17], 24, false);
				case 2:
					animation.add('static', [2]);
					animation.add('pressed', [6, 10], 12, false);
					animation.add('confirm', [14, 18], 12, false);
				case 3:
					animation.add('static', [3]);
					animation.add('pressed', [7, 11], 12, false);
					animation.add('confirm', [15, 19], 24, false);
			}
		}
		else
		{
			frames = Paths.getSparrowAtlas(texture);
			animation.addByPrefix('green', 'arrowUP');
			animation.addByPrefix('blue', 'arrowDOWN');
			animation.addByPrefix('purple', 'arrowLEFT');
			animation.addByPrefix('red', 'arrowRIGHT');

			mobile.MobileOptimization.applyNoteSmoothing(this, mobile.MobileOptimization.usePixelNoteSkin(PlayState.isPixelStage));
			setGraphicSize(Std.int(width * mobile.MobileOptimization.noteDisplayScale(0.7)));

			switch (Math.abs(noteData) % 4)
			{
				case 0:
					animation.addByPrefix('static', 'arrowLEFT');
					animation.addByPrefix('pressed', 'left press', 24, false);
					animation.addByPrefix('confirm', 'left confirm', 24, false);
				case 1:
					animation.addByPrefix('static', 'arrowDOWN');
					animation.addByPrefix('pressed', 'down press', 24, false);
					animation.addByPrefix('confirm', 'down confirm', 24, false);
				case 2:
					animation.addByPrefix('static', 'arrowUP');
					animation.addByPrefix('pressed', 'up press', 24, false);
					animation.addByPrefix('confirm', 'up confirm', 24, false);
				case 3:
					animation.addByPrefix('static', 'arrowRIGHT');
					animation.addByPrefix('pressed', 'right press', 24, false);
					animation.addByPrefix('confirm', 'right confirm', 24, false);
			}
		}
		updateHitbox();

		if(lastAnim != null)
		{
			playAnim(lastAnim, true);
		}

		// Apply filtering last so atlas/animation reloads cannot leave receptors
		// with the pixel-art default on regular stages.
		mobile.MobileOptimization.applyNoteSmoothing(this, mobile.MobileOptimization.usePixelNoteSkin(PlayState.isPixelStage));
	}

	public function postAddedToGroup() {
		playAnim('static');
		x += Note.swagWidth * noteData;
		x += 50;
		x += ((FlxG.width / 2) * player);
		ID = noteData;
	}

	override function update(elapsed:Float) {
		if (ClientPrefs.ffmpegMode) elapsed = 1 / ClientPrefs.targetFPS;
		if(resetAnim > 0) {
			resetAnim -= elapsed;
			if(resetAnim <= 0) {
				playAnim('static');
				resetAnim = 0;
			}
		}
		final currentAnim = animation == null ? null : animation.curAnim;
		// A one-frame static receptor has no animation work to perform.
		if (ClientPrefs.skipStaticReceptorUpdates && resetAnim <= 0 &&
			currentAnim != null && currentAnim.name == 'static' && currentAnim.numFrames <= 1)
			return;
		super.update(elapsed);
	}

	public function playAnim(anim:String, ?force:Bool = false, ?r:FlxColor, ?g:FlxColor, ?b:FlxColor) {
		final currentAnim = animation == null ? null : animation.curAnim;
		final duplicateActiveAnim:Bool = ClientPrefs.skipDuplicateReceptorPlays && !force &&
			currentAnim != null && currentAnim.name == anim && currentAnim.numFrames <= 1 && !currentAnim.finished;
		if (!duplicateActiveAnim) animation.play(anim, force);
		if(animation.curAnim != null)
		{
			final needsAlignment:Bool = !ClientPrefs.cacheReceptorAlignment || force ||
				alignedAnimation != animation.curAnim || alignedFrame != frame;
			if (needsAlignment)
			{
				centerOffsets();
				centerOrigin();
				alignedAnimation = animation.curAnim;
				alignedFrame = frame;
			}
		}
		if(useRGBShader)
		{
			rgbShader.enabled = (animation.curAnim != null && animation.curAnim.name != 'static');
			if (r != null && g != null && b != null) updateRGBColors(r, g, b);
		} else if (!useRGBShader && rgbShader != null) rgbShader.enabled = false;
	}
	public function updateNoteSkin(noteskin:String) {
			if (texture == "noteskins/" + noteskin || noteskin == ogNoteskin || texture == noteskin) return; //if the noteskin to change to is the same as before then don't update it
			if (noteskin != null && noteskin.length > 0) texture = "noteskins/" + noteskin;
			else texture = "noteskins/NOTE_assets" + Note.getNoteSkinPostfix();
	}

	public function updateRGBColors(?r:FlxColor, ?g:FlxColor, ?b:FlxColor) {
        if (rgbShader != null && useRGBShader)
		{
			rgbShader.r = r;
			rgbShader.g = g;
			rgbShader.b = b;
		}
	}
	public function resetRGB()
	{
		if (rgbShader != null && animation.curAnim != null && animation.curAnim.name == 'static')
		{
			switch (ClientPrefs.noteColorStyle)
			{
				case 'Quant-Based', 'Rainbow', 'Char-Based':
				rgbShader.r = 0xFFF9393F;
				rgbShader.g = 0xFFFFFFFF;
				rgbShader.b = 0xFF651038;
				case 'Grayscale':
				rgbShader.r = 0xFFA0A0A0;
				rgbShader.g = FlxColor.WHITE;
				rgbShader.b = 0xFF424242;
				default:

			}
			rgbShader.enabled = false;
		}
	}
}
