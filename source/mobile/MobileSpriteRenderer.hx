package mobile;

import flixel.FlxBasic;
import flixel.FlxG;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.graphics.frames.FlxFrame.FlxFrameType;

/**
 * Optional mobile scene renderer.
 *
 * It keeps Flixel's member order and its camera, culling, frame, blend and
 * shader paths. Only direct FlxSprite members use the specialized draw path;
 * nested groups and non-sprite objects keep their own draw implementations.
 */
@:access(flixel.FlxBasic)
@:access(flixel.FlxCamera)
@:access(flixel.FlxSprite)
class MobileSpriteRenderer
{
	// Scene membership is usually stable for an entire song. Cache the exact
	// base-FlxSprite classification so Type.getClass isn't repeated every draw.
	// References are checked per slot, so add/remove/reorder operations refresh
	// only the entries that actually changed.
	private static var cachedSceneMemberArray:Dynamic = null;
	private static var cachedSceneMemberRefs:Array<FlxBasic> = [];
	private static var cachedSceneSpriteFlags:Array<Bool> = [];

	public static function drawMembers<T:FlxBasic>(
		members:Array<T>,
		groupCameras:Array<FlxCamera>,
		memberCount:Int = -1
	):Void
	{
		if (members == null) return;

		final drawLength:Int = memberCount < 0 ? members.length : Std.int(Math.min(memberCount, members.length));
		if (drawLength <= 0) return;
		refreshSceneTypeCache(members, drawLength);

		final oldDefaultCameras:Array<FlxCamera> = FlxCamera._defaultCameras;
		// Avoid writing the global camera context when this group already owns it.
		final restoreDefaultCameras:Bool = groupCameras != null && groupCameras != oldDefaultCameras;
		if (restoreDefaultCameras)
			FlxCamera._defaultCameras = groupCameras;

		final inheritedCameras:Array<FlxCamera> = FlxCamera._defaultCameras;
		final hasSingleInheritedCamera:Bool = inheritedCameras != null && inheritedCameras.length == 1;
		final inheritedCamera:FlxCamera = hasSingleInheritedCamera ? inheritedCameras[0] : null;
		final inheritedCameraVisible:Bool = inheritedCamera != null && inheritedCamera.visible && inheritedCamera.exists;
		final renderTile:Bool = FlxG.renderTile;
		var i:Int = 0;
		while (i < drawLength)
		{
			final memberIndex:Int = i++;
			final basic:FlxBasic = members[memberIndex];
			if (basic == null || !basic.exists || !basic.visible) continue;

			// Only the exact base FlxSprite is safe to draw through the shared
			// primitive path. Cached flags preserve the virtual draw path for
			// SpriteGroups, FlxBars and custom subclasses.
			if (cachedSceneSpriteFlags[memberIndex])
			{
				final sprite:FlxSprite = cast basic;
				if (hasSingleInheritedCamera && sprite._cameras == null)
				{
					if (inheritedCameraVisible)
						drawSpriteOnCameraValidated(sprite, inheritedCamera, renderTile);
				}
				else
					drawSpriteVisible(sprite, inheritedCameras, renderTile);
			}
			else
				basic.draw();
		}

		if (restoreDefaultCameras)
			FlxCamera._defaultCameras = oldDefaultCameras;
	}

	/** Refresh cached scene member types only when the array or a slot changes. */
	private static function refreshSceneTypeCache<T:FlxBasic>(members:Array<T>, memberCount:Int):Void
	{
		if (cachedSceneMemberArray != members)
		{
			cachedSceneMemberArray = members;
			cachedSceneMemberRefs.resize(memberCount);
			cachedSceneSpriteFlags.resize(memberCount);
			var i:Int = 0;
			while (i < memberCount)
			{
				final basic:FlxBasic = cast members[i];
				cachedSceneMemberRefs[i] = basic;
				cachedSceneSpriteFlags[i] = basic != null && Type.getClass(basic) == FlxSprite;
				i++;
			}
			return;
		}

		if (cachedSceneMemberRefs.length != memberCount)
		{
			cachedSceneMemberRefs.resize(memberCount);
			cachedSceneSpriteFlags.resize(memberCount);
		}

		var i:Int = 0;
		while (i < memberCount)
		{
			final basic:FlxBasic = cast members[i];
			if (cachedSceneMemberRefs[i] != basic)
			{
				cachedSceneMemberRefs[i] = basic;
				cachedSceneSpriteFlags[i] = basic != null && Type.getClass(basic) == FlxSprite;
			}
			i++;
		}
	}

	/** Release references to a finished PlayState so cached scene objects can be collected. */
	public static function clearSceneTypeCache():Void
	{
		cachedSceneMemberArray = null;
		cachedSceneMemberRefs.resize(0);
		cachedSceneSpriteFlags.resize(0);
	}

	/** Direct typed path for Note arrays: no per-note downcast or virtual draw dispatch. */
	public static function drawSprites<T:FlxSprite>(
		members:Array<T>,
		groupCameras:Array<FlxCamera>,
		memberCount:Int = -1
	):Void
	{
		if (members == null) return;

		final drawLength:Int = memberCount < 0 ? members.length : Std.int(Math.min(memberCount, members.length));
		if (drawLength <= 0) return;

		final oldDefaultCameras:Array<FlxCamera> = FlxCamera._defaultCameras;
		// Most note groups keep the same camera context across consecutive draws.
		final restoreDefaultCameras:Bool = groupCameras != null && groupCameras != oldDefaultCameras;
		if (restoreDefaultCameras)
			FlxCamera._defaultCameras = groupCameras;

		final inheritedCameras:Array<FlxCamera> = FlxCamera._defaultCameras;

		// Notes almost always inherit the same single gameplay camera. Validate
		// that camera once for the whole group instead of repeating two camera
		// state checks for every arrow. Per-sprite camera overrides still use the
		// full Flixel-compatible path below.
		if (inheritedCameras != null && inheritedCameras.length == 1)
		{
			final camera:FlxCamera = inheritedCameras[0];
			final inheritedCameraVisible:Bool = camera != null && camera.visible && camera.exists;
			// These values are shared by every inherited note in this group. Hoist
			// them out of the hot loop instead of asking Flixel to resolve the same
			// renderer mode for every arrow.
			final renderTile:Bool = FlxG.renderTile;
			var i:Int = 0;
			while (i < drawLength)
			{
				final sprite:FlxSprite = members[i++];
				if (sprite == null || !sprite.exists || !sprite.visible) continue;
				if (sprite._cameras == null)
				{
					if (inheritedCameraVisible)
						drawSpriteOnCameraValidated(sprite, camera, renderTile);
				}
				else
					drawSpriteVisible(sprite, inheritedCameras, renderTile);
			}
		}
		else
		{
			final renderTile:Bool = FlxG.renderTile;
			var i:Int = 0;
			while (i < drawLength)
			{
				final sprite:FlxSprite = members[i++];
				if (sprite != null && sprite.exists && sprite.visible)
					drawSpriteVisible(sprite, inheritedCameras, renderTile);
			}
		}

		if (restoreDefaultCameras)
			FlxCamera._defaultCameras = oldDefaultCameras;
	}

	/** Prepare frame state once before drawing a sprite to one or more cameras. */
	private static inline function prepareSpriteForDraw(sprite:FlxSprite):Bool
	{
		sprite.checkEmptyFrame();
		if (sprite.alpha == 0 || sprite._frame.type == FlxFrameType.EMPTY) return false;
		if (sprite.dirty) sprite.calcFrame(sprite.useFramePixels);
		return true;
	}

	/** Camera state was checked once for the whole inherited-camera note group. */
	private static inline function drawSpriteOnCameraValidated(
		sprite:FlxSprite,
		camera:FlxCamera,
		renderTile:Bool
	):Void
	{
		#if FLX_DEBUG
		sprite.draw();
		#else
		if (!prepareSpriteForDraw(sprite)) return;
		drawPreparedSpriteOnCamera(sprite, camera, renderTile);
		#end
	}

	/** Draw a sprite whose empty-frame and dirty-frame state is already current. */
	private static inline function drawPreparedSpriteOnCamera(
		sprite:FlxSprite,
		camera:FlxCamera,
		renderTile:Bool
	):Void
	{
		#if FLX_DEBUG
		sprite.draw();
		#else
		if (!sprite.isOnScreen(camera)) return;

		// Flixel's GPU/tile renderer always takes drawComplex(). Hoist that
		// group-wide decision so dense note lists avoid a virtual isSimpleRender()
		// call and its per-sprite checks on every arrow. Keep Flixel's original
		// method for the blitting path to preserve subclass overrides exactly.
		if (renderTile)
			sprite.drawComplex(camera);
		else if (sprite.isSimpleRender(camera))
			sprite.drawSimple(camera);
		else
			sprite.drawComplex(camera);
		#end
	}

	/** Checked entry point for callers that do not already test visibility. */
	public static inline function drawSprite(sprite:FlxSprite, inheritedCameras:Array<FlxCamera>):Void
	{
		if (sprite == null || !sprite.exists || !sprite.visible) return;
		drawSpriteVisible(sprite, inheritedCameras, FlxG.renderTile);
	}

	/**
	 * Draw an already-visible sprite through Flixel's frame and GPU batching
	 * methods. The typed note loop can use this directly after one visibility
	 * check, avoiding duplicate per-note branches.
	 */
	private static inline function drawSpriteVisible(sprite:FlxSprite, inheritedCameras:Array<FlxCamera>, renderTile:Bool):Void
	{
		#if FLX_DEBUG
		sprite.draw();
		#else
		if (!prepareSpriteForDraw(sprite)) return;

		final spriteCameras:Array<FlxCamera> = sprite._cameras == null ? inheritedCameras : sprite._cameras;
		final cameraLength:Int = spriteCameras == null ? 0 : spriteCameras.length;

		// Gameplay notes normally inherit one camera. Keep that common case
		// branch-light instead of setting up a generic camera loop per arrow.
		if (cameraLength == 1)
		{
			final camera:FlxCamera = spriteCameras[0];
			if (camera != null && camera.visible && camera.exists)
				drawPreparedSpriteOnCamera(sprite, camera, renderTile);
			return;
		}

		var cameraIndex:Int = 0;
		while (cameraIndex < cameraLength)
		{
			final camera:FlxCamera = spriteCameras[cameraIndex++];
			if (camera == null || !camera.visible || !camera.exists) continue;
			drawPreparedSpriteOnCamera(sprite, camera, renderTile);
		}
		#end
	}

	/**
	 * Pre-build a few static sprite frames per update during level entry.
	 * This moves one-time frame preparation away from the first gameplay draw.
	 * It never drops, merges, or changes the timing of a sprite.
	 */
	public static function prepareStaticMembers(
		members:Array<FlxBasic>,
		startIndex:Int,
		memberCount:Int,
		maxSprites:Int = 3,
		maxVisited:Int = 12
	):Int
	{
		if (members == null || maxSprites <= 0 || maxVisited <= 0) return startIndex;

		final limit:Int = Std.int(Math.min(memberCount, members.length));
		var index:Int = Std.int(Math.max(0, startIndex));
		var prepared:Int = 0;
		var visited:Int = 0;
		// Bound inspected entries as well as prepared sprites. Otherwise a state
		// full of animated/non-sprite objects could scan the entire scene in one frame.
		while (index < limit && prepared < maxSprites && visited < maxVisited)
		{
			final basic:FlxBasic = members[index++];
			visited++;
			final sprite:FlxSprite = basic == null ? null : Std.downcast(basic, FlxSprite);
			if (sprite == null || !sprite.exists || !sprite.visible || sprite.animation == null ||
				sprite.animation.curAnim != null || !sprite.dirty)
				continue;

			sprite.checkEmptyFrame();
			if (sprite.alpha != 0 && sprite._frame.type != FlxFrameType.EMPTY)
				sprite.calcFrame(sprite.useFramePixels);
			prepared++;
		}
		return index;
	}
}
