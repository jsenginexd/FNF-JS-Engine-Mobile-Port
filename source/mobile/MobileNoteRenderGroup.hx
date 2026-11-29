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


	/**
	 * Copy the already-sorted gameplay list into a dedicated draw list.
	 * Keep the exact source order: regrouping near-depth notes by lane or shader
	 * can visibly change overlap and make dense note stacks look uneven.
	 */
	public function rebuildRenderMembers(source:Array<Note>, order:Int = FlxSort.DESCENDING):Void
	{
		cachedRenderMembers.resize(0);
		for (note in source)
			if (note != null && note.exists)
				cachedRenderMembers.push(note);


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
