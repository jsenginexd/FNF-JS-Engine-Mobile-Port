package mobile;

import flixel.group.FlxGroup.FlxTypedGroup;

/**
 * Mobile note group.
 *
 * Keep Flixel's original draw implementation until the custom indexed renderer
 * has passed on-device visibility and camera-routing tests. The previous
 * shortcut could omit notes in some render configurations.
 */
class MobileNoteRenderGroup extends FlxTypedGroup<Note>
{
	override public function draw():Void
	{
		super.draw();
	}
}
