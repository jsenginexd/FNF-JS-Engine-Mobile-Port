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

	/**
	 * Keep a direct reference to the live gameplay list instead of copying every
	 * active note into a second array. The source list is stable for the lifetime
	 * of PlayState; drawSprites already skips null, dead and invisible entries.
	 * This preserves exact order and overlapping notes while avoiding a full
	 * O(n) copy and duplicate references whenever the chart is re-sorted.
	 */
	public function rebuildRenderMembers(source:Array<Note>, order:Int = 0):Void
	{
		cachedRenderMembers = source == null ? [] : source;
	}

	override public function draw():Void
	{
		// Keep note and sustain rendering on Flixel's canonical path while the
		// compact renderer's transform/clip parity is being validated.
		// This preserves native flip, clipping, camera and draw-order behavior.
		super.draw();
	}
}
