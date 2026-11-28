package mobile;

import flixel.FlxCamera;
import flixel.group.FlxGroup.FlxTypedGroup;

/**
 * Mobile-only note group with a compact indexed draw traversal.
 *
 * Keep Flixel's per-sprite draw path so camera bounds, shaders, texture
 * filtering, blend modes and custom note effects remain compatible.
 */
class MobileNoteRenderGroup extends FlxTypedGroup<Note>
{
	override public function draw():Void
	{
		if (!ClientPrefs.fastMobileNoteRenderLoop)
		{
			super.draw();
			return;
		}

		// Snapshot the backing array and its length once. The indexed loop avoids
		// iterator/closure overhead in the hot path and preserves member order.
		final drawMembers:Array<Note> = members;
		final drawCount:Int = drawMembers.length;
		if (drawCount == 0) return;

		final groupCameras:Array<FlxCamera> = cameras;
		// Most note groups use the global default cameras. Avoid touching
		// FlxCamera's shared camera state in that common case.
		if (groupCameras == null)
		{
			var index:Int = 0;
			while (index < drawCount)
			{
				final note:Note = drawMembers[index];
				if (note != null && note.exists && note.visible)
					note.draw();
				index++;
			}
			return;
		}

		final previousCameras:Array<FlxCamera> = @:privateAccess FlxCamera._defaultCameras;
		@:privateAccess FlxCamera._defaultCameras = groupCameras;
		try
		{
			var index:Int = 0;
			while (index < drawCount)
			{
				final note:Note = drawMembers[index];
				if (note != null && note.exists && note.visible)
					note.draw();
				index++;
			}
		}
		catch (error:Dynamic)
		{
			// Restore shared camera state even if a custom note draw throws.
			@:privateAccess FlxCamera._defaultCameras = previousCameras;
			throw error;
		}
		// Restore the previous cameras after a successful draw as well.
		@:privateAccess FlxCamera._defaultCameras = previousCameras;
	}
}
