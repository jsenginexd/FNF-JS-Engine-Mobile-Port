package mobile;

import flixel.group.FlxGroup.FlxTypedGroup;

/**
 * Compact note renderer.
 *
 * The active-note snapshot avoids scanning the full recycled note pool.
 * MobileSpriteRenderer then draws each note through Flixel's normal frame,
 * camera, culling, transform and shader routines without changing draw order.
 */
class MobileNoteRenderGroup extends FlxTypedGroup<Note>
{
	private var cachedRenderMembers:Array<Note> = [];

	/** Script/modchart compatibility can fall back to Flixel's live group draw. */
	public var useCompactRendering:Bool = false;

	/** Copy the active gameplay order into the renderer's reusable draw list. */
	public function rebuildRenderMembers(source:Array<Note>, order:Int = 0):Void
	{
		cachedRenderMembers.resize(0);
		for (note in source)
			if (note != null && note.exists)
				cachedRenderMembers.push(note);
	}

	override public function draw():Void
	{
		if (!useCompactRendering || !ClientPrefs.advancedMobileRenderer)
		{
			super.draw();
			return;
		}

		mobile.MobileSpriteRenderer.drawMembers(cachedRenderMembers, cameras);
	}
}
