package mobile;

import flixel.FlxCamera;
import flixel.graphics.frames.FlxFrame.FlxFrameType;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.util.FlxSort;

/**
 * Compact mobile note renderer.
 *
 * Flixel's normal group renderer scans every pooled member on every frame.
 * This renderer draws a compact snapshot rebuilt after note ordering changes,
 * so inactive pooled notes do not cost a per-frame traversal. Each note still
 * uses FlxSprite's existing frame, camera, transform and shader draw routines
 * while bypassing per-note group/camera dispatch overhead.
 */
@:access(flixel.FlxBasic)
@:access(flixel.FlxCamera)
@:access(flixel.FlxSprite)
class MobileNoteRenderGroup extends FlxTypedGroup<Note>
{
	private var cachedRenderMembers:Array<Note> = [];

	/** Script/modchart compatibility can fall back to Flixel's live group draw. */
	public var useCompactRendering:Bool = true;

	private static var renderSortOrder:Int = FlxSort.DESCENDING;

	private static function sortOverlayRenderNotes(a:Note, b:Note):Int
	{
		if (a == null) return b == null ? 0 : 1;
		if (b == null) return -1;

		final bucketSize:Float = mobile.MobileOptimization.NOTE_RENDER_DEPTH_BUCKET;
		final bucketA:Float = Math.floor(a.y / bucketSize);
		final bucketB:Float = Math.floor(b.y / bucketSize);
		if (bucketA != bucketB)
		{
			if (renderSortOrder == FlxSort.ASCENDING) return bucketA < bucketB ? -1 : 1;
			return bucketA > bucketB ? -1 : 1;
		}
		if (a.noteData != b.noteData) return a.noteData < b.noteData ? -1 : 1;
		final yOrder:Int = FlxSort.byValues(renderSortOrder, a.y, b.y);
		if (yOrder != 0) return yOrder;
		final sideA:Int = a.mustPress ? 1 : 0;
		final sideB:Int = b.mustPress ? 1 : 0;
		return sideA < sideB ? -1 : (sideA > sideB ? 1 : 0);
	}

	/**
	 * Copy the gameplay-ordered active list into a dedicated draw list.
	 * Only this draw list may use depth-band palette batching, so note-hit and
	 * update callback ordering stays identical to the original engine.
	 */
	public function rebuildRenderMembers(source:Array<Note>, order:Int = FlxSort.DESCENDING):Void
	{
		cachedRenderMembers.resize(0);
		for (note in source)
			if (note != null && note.exists)
				cachedRenderMembers.push(note);

		renderSortOrder = order;
		var batchByPalette:Bool = ClientPrefs.overlayNotes && ClientPrefs.enableColorShader &&
			ClientPrefs.noteColorStyle == 'Normal';
		if (batchByPalette)
		{
			for (note in cachedRenderMembers)
			{
				if (note.noteType != null && note.noteType.length > 0)
				{
					batchByPalette = false;
					break;
				}
			}
		}
		if (batchByPalette && cachedRenderMembers.length > 1)
			cachedRenderMembers.sort(sortOverlayRenderNotes);
	}

	override public function draw():Void
	{
		if (!useCompactRendering)
		{
			super.draw();
			return;
		}

		// Match FlxTypedGroup camera routing without scanning pooled members.
		final oldDefaultCameras:Array<FlxCamera> = FlxCamera._defaultCameras;
		final groupCameras:Array<FlxCamera> = cameras;
		if (groupCameras != null)
			FlxCamera._defaultCameras = groupCameras;
		final inheritedCameras:Array<FlxCamera> = FlxCamera._defaultCameras;

		final renderLength:Int = cachedRenderMembers.length;
		var i:Int = 0;
		while (i < renderLength)
		{
			final note:Note = cachedRenderMembers[i++];
			if (note == null || !note.exists || !note.visible) continue;

			#if FLX_DEBUG
			note.draw();
			#else
			// Match FlxSprite.draw() while avoiding a camera-array lookup and a
			// virtual draw dispatch for every chart note.
			note.checkEmptyFrame();
			if (note.alpha == 0 || note._frame.type == FlxFrameType.EMPTY) continue;
			if (note.dirty) note.calcFrame(note.useFramePixels);

			final noteCameras:Array<FlxCamera> = note._cameras == null ? inheritedCameras : note._cameras;
			final cameraLength:Int = noteCameras == null ? 0 : noteCameras.length;
			var cameraIndex:Int = 0;
			while (cameraIndex < cameraLength)
			{
				final camera:FlxCamera = noteCameras[cameraIndex++];
				if (camera == null || !camera.visible || !camera.exists || !note.isOnScreen(camera)) continue;
				if (note.isSimpleRender(camera))
					note.drawSimple(camera);
				else
					note.drawComplex(camera);
			}
			#end
		}

		FlxCamera._defaultCameras = oldDefaultCameras;
	}
}
