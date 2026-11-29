package mobile;

import flixel.group.FlxGroup.FlxTypedGroup;

/**
 * Compact mobile note renderer.
 *
 * Flixel's normal group renderer scans every pooled member on every frame.
 * This renderer draws a compact snapshot rebuilt after note ordering changes,
 * so inactive pooled notes do not cost a per-frame traversal. Each note still
 * uses FlxSprite's existing frame, camera, transform and shader draw routines
 * while bypassing per-note group/camera dispatch overhead.
 */
@:access(flixel.FlxCamera)
class MobileNoteRenderGroup extends FlxTypedGroup<Note>
{
	private var cachedRenderMembers:Array<Note> = [];

	/** Script/modchart compatibility can fall back to Flixel's live group draw. */
	public var useCompactRendering:Bool = true;

	public function rebuildRenderMembers(source:Array<Note>):Void
	{
		// The live-note list already tracks spawn, removal and sort order.
		// Share it directly instead of copying every Note reference into a second array.
		cachedRenderMembers = source;
	}

	override public function draw():Void
	{
		if (!useCompactRendering)
		{
			super.draw();
			return;
		}

		// Match FlxTypedGroup.draw() camera routing while avoiding its pooled-member scan.
		final oldDefaultCameras = flixel.FlxCamera._defaultCameras;
		if (cameras != null)
			flixel.FlxCamera._defaultCameras = cameras;

		final renderLength:Int = cachedRenderMembers.length;
		var i:Int = 0;
		while (i < renderLength)
		{
			final note:Note = cachedRenderMembers[i++];
			if (note != null && note.exists && note.visible)
				note.draw();
		}

		flixel.FlxCamera._defaultCameras = oldDefaultCameras;
	}
}
