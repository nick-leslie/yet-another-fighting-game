/*
This file is the starting point of your game.

Some important procedures are:
- game_init_window: Opens the window
- game_init: Sets up the game state
- game_update: Run once per frame
- game_should_close: For stopping your game when close button is pressed
- game_shutdown: Shuts down game and frees memory
- game_shutdown_window: Closes window

The procs above are used regardless if you compile using the `build_release`
script or the `build_hot_reload` script. However, in the hot reload case, the
contents of this file is compiled as part of `build/hot_reload/game.dll` (or
.dylib/.so on mac/linux). In the hot reload cases some other procedures are
also used in order to facilitate the hot reload functionality:

- game_memory: Run just before a hot reload. That way game_hot_reload.exe has a
	pointer to the game's memory that it can hand to the new game DLL.
- game_hot_reloaded: Run after a hot reload so that the `g` global
	variable can be set to whatever pointer it was in the old DLL.

NOTE: When compiled as part of `build_release`, `build_debug` or `build_web`
then this whole package is just treated as a normal Odin package. No DLL is
created.
*/

package game

import "core:log"
import "base:runtime"
// import "core:math/linalg"
import rl "vendor:raylib"
import gk "game_kernel"
// import "vendor:raylib/rlgl"
import clay "../libs/clay-odin"
// import psy "./physics"
import vmem "core:mem/virtual"
import chars "./characters"
import "core:time"
import char "./characters"
import render "rendering"
@(require) import "./launchOpts"
@(require) import "core:sync"
@(require) import "core:prof/spall"
import "./rollback"
import "core:hash/xxhash"
import "core:slice"

USE_PROFILING :: #config(USE_PROFILING, false)


PIXEL_WINDOW_HEIGHT :: 180


// do we want this to be a union
Screen :: union {
    InRound,
    MainMenu,
    CharecterSelect,
}
InRound :: struct {

}
MainMenu :: struct {
    controller_ui_index:int,
    elements:[MENU_INTERACTIVE_ELEMENTS]ControllerUiElement,
}

CharecterSelect :: struct {

}

Game_Memory :: struct {
	app_run:        bool,
	screen:         Screen,
	game_run: 		bool,
	arena:     		vmem.Arena,
	frame:          int,
	start_time:		Maybe(time.Time),
	world: 		    gk.World(char.Charecter),
	model_tmp: 		rl.Model,
	animations_tmp: [^]rl.ModelAnimation,
	animations_count_tmp:i32,
	clay_arena:     clay.Arena,
	clay_ctx:       ^clay.Context,
	cam: 			rl.Camera3D,
	network_session:SessionMannager,
	rollback_mannager: rollback.RollbackMannager(char.Charecter),
	p1_input_mannager:ControlsSettings,
	p2_input_mannager:ControlsSettings,
	// setup game arena
	fonts: 			[dynamic]render.Raylib_Font,
}


ROUND_DURATION_SECONDS :: 90

CAMERA_DISTANCE :: 70
CAMERA_POSITION :: Vec3{0, 0, CAMERA_DISTANCE}
CAMERA_TARGET   :: Vec3 {0,25,0}
Vec3 :: [3]f32
Vec364 :: [3]f64
Vec2 :: [2]f32
Vec264 :: [2]f64
Vec4 :: [4]f32

Quat :: quaternion128

FLOOR_POSITION: Vec3 = {0, 0, 0}
QUAT_IDENTITY: Quat = 1
VEC3_ZERO: Vec3 = 0
UP :: Vec3{0, 1, 0}
FLOOR_EXTENT: Vec3={150, 0.05, 10}
debugModeEnabled := false
//this kinda sucks but isnt the worst
g: ^Game_Memory

g_context: runtime.Context

default_font:rl.Font

game_camera :: proc() ->rl.Camera3D {

	return rl.Camera3D {
		position   = CAMERA_POSITION,
		target     = CAMERA_TARGET, // target 0,0
		up         = UP,
		fovy       = 60.0,
		projection = rl.CameraProjection.PERSPECTIVE,
	}
}

ui_camera :: proc() -> rl.Camera2D {
	return {zoom = f32(rl.GetScreenHeight()) / PIXEL_WINDOW_HEIGHT}
}


free_cam := false

draw_game :: proc() {
	rl.BeginDrawing()
	rl.ClearBackground(rl.BLACK)
	if rl.IsKeyPressed(.F) {
		free_cam = !free_cam
	}
	if free_cam {
		rl.UpdateCamera(&g.cam,.FREE)
	} else {
	}
	if rl.IsKeyPressed(.R) && free_cam == false{
		g.cam = game_camera() // we may want to only do this once but tmp for now
	}
	rl.BeginMode3D(g.cam)
	rl.DrawModel(g.model_tmp,{0,0,0},10,rl.WHITE)
	render.charecter_draw(g.world.p1,true)
	render.charecter_draw(g.world.p2,true)
	render.charecter_draw_hit_boxes(g.world.p1)
	render.charecter_draw_hit_boxes(g.world.p2)
	rl.DrawCube(FLOOR_POSITION, 100, 1, 1, rl.WHITE)
	// rl.DrawModelEx(g.model_tmp,{0,0,0},{-1,0,0},90,500,rl.WHITE)

	rl.DrawCircle3D(CAMERA_TARGET,1,{},0,rl.BLUE)

	rl.EndMode3D()

	clay.SetPointerState(rl.GetMousePosition(), rl.IsMouseButtonDown(rl.MouseButton.LEFT))
    clay.UpdateScrollContainers(false, rl.GetMouseWheelMoveV(), rl.GetFrameTime())
    clay.SetLayoutDimensions({cast(f32)rl.GetRenderWidth(), cast(f32)rl.GetRenderHeight() })
	if (rl.IsKeyPressed(.C)) {
        debugModeEnabled = !debugModeEnabled
        clay.SetDebugModeEnabled(debugModeEnabled)
    }
	commands := create_debug_ui_layout()

	//something is going wrong with the interactions between the cam and clay
	render.clay_raylib_render(&commands,context.temp_allocator)
	// rl.DrawFPS(5, 50)

	rl.EndDrawing()
}

draw_main_menu :: proc(screen:^MainMenu) {
   	rl.BeginDrawing()
   	clay.SetPointerState(rl.GetMousePosition(), rl.IsMouseButtonDown(rl.MouseButton.LEFT))
    clay.UpdateScrollContainers(false, rl.GetMouseWheelMoveV(), rl.GetFrameTime())
    clay.SetLayoutDimensions({cast(f32)rl.GetRenderWidth(), cast(f32)rl.GetRenderHeight() })
	if (rl.IsKeyPressed(.C)) {
        debugModeEnabled = !debugModeEnabled
        clay.SetDebugModeEnabled(debugModeEnabled)
    }
   	commands := create_menu_ui_layout(&screen.elements)

	//something is going wrong with the interactions between the cam and clay
	render.clay_raylib_render(&commands,context.temp_allocator)
	rl.EndDrawing()
}
// last_world_state:gk.SerlizedWorld
//


run_game_kernel :: proc(inputs:[2]gk.Input,last_state:rollback.RollbackState($CU),frame:int) -> rollback.RollbackState(CU) {
    gk.deserlize_world(last_state.world_state,&g.world)

   	gk.world_tic(&g.world,inputs[0],inputs[1],frame)
   	gk.world_physics_tic(&g.world)

    return save_word(g.world,frame)
}

save_word :: proc(world:gk.World($CU),frame:int) -> rollback.RollbackState(CU) {
 serlized_world := gk.serlize_world(world)
    bytes := slice.bytes_from_ptr(&serlized_world, size_of(serlized_world))
    h64 := xxhash.XXH3_64(bytes)
    return rollback.RollbackState(char.Charecter) {
        frame_number=frame,
        world_state = serlized_world,
        hash = h64,
    }
}

run_game_sim :: proc(frame:int) {
    last_state := rollback.get_last_state(g.rollback_mannager)
    rollback_frame := rollback.drain_remote_input_queue_and_correct_buffer(&g.rollback_mannager)
    if rollback_frame != nil {
        last_state = rollback.resimulate(&g.rollback_mannager,rollback_frame.?,frame)
    }
    p1_input := poll_charecter_input(g.p1_input_mannager.controls,last_state.world_state.p1.p1_side) if g.p1_input_mannager.remote == false else rollback.get_remote_input_or_predict(g.rollback_mannager,frame)
    p2_input := poll_charecter_input(g.p1_input_mannager.controls,last_state.world_state.p2.p1_side) if g.p2_input_mannager.remote == false else rollback.get_remote_input_or_predict(g.rollback_mannager,frame)
    // this is dumb
    log.debug(p1_input,p2_input)
    state := run_game_kernel({p1_input,p2_input},last_state,frame)
    rollback.save_new_state(&g.rollback_mannager,state)
    log.debug(g.rollback_mannager.current_frame,frame)
}

// run_game_sim :: proc(world:^gk.World($C),frame:int) {
//     rollback_to_p1 := push_to_input_buffer(&g.p1_input_mannager,frame,world.p1.serlized_state.p1_side)
//     rollback_to_p2 := push_to_input_buffer(&g.p2_input_mannager,frame,world.p2.serlized_state.p1_side)
//     // log.debug(
//     //     "remote read index",g.p2_input_mannager.remote_inputs.read_index,
//     //     "write index",g.p2_input_mannager.remote_inputs.inner.index)
//
//     if rollback_to_p1 != -1 {
//         log.debug("p1 rolling back")
//         rollback_correct_frame(&g.rollback_state,world,rollback_to_p1)
//     }
//     if rollback_to_p2 != -1 {
//         log.debug("p2 rolling back")
//             //we have a rollback issue where we are not pusing fully to buffer
//     	    // assert(false,"we have a rollback")
//         rollback_correct_frame(&g.rollback_state,world,rollback_to_p2)
//     }
//     p1_input := get_input_at_frame(&g.p1_input_mannager,frame)
//     p2_input := get_input_at_frame(&g.p2_input_mannager,frame)
//
//
//     if ODIN_DEBUG == true {
//         debug_rollback(&g.rollback_state,world,DEBUG_ROLLBACK_FRAMES)
//     }
//
//     // last_world_state := get_current_state(&g.rollback_state)
//     // log.debug(g.rollback_state.current_index)
//     // gk.deserlize_world(last_world_state.world_state,&g.world)
//
//    	gk.world_tic(world,p1_input,p2_input,frame)
//    	gk.world_physics_tic(world)
//    	save_current_world_state(&g.rollback_state,world^)
//     // resend_packets(&g.network_mannager,frame) // is here the right place for it
//     netcode.resend_messages(&g.network_session.udp,g.frame)
//    	g.frame +=1
// }


@(export)
game_update :: proc() {
    if rl.IsKeyPressed(.ESCAPE) {
  		g.app_run = false
   	}
    if g.app_run == false {
       	g.frame +=1
        return
    }
    switch &screen in g.screen {
    case InRound:
        if rl.IsKeyPressed(.P) {
            // this sucks
            // g.network_mannager.should_run = !g.network_mannager.should_run
            g.game_run = !g.game_run
        }
        key_prt,in_remap := g.p1_input_mannager.inRemapMode.?
        if in_remap {
            key := rl.GetKeyPressed()
            if key != rl.KeyboardKey.KEY_NULL {
                key_prt^ = key
                g.p1_input_mannager.inRemapMode = nil
            }
        }
        if g.game_run == true && in_remap == false{
            // the remote player should be the only one that decides when roll back
            // if g.start_time != nil && time.diff(time.now(),g.start_time.?) < 0 {
       	        run_game_sim(g.frame)
            // }
        }
    	draw_game()
    case MainMenu:
        draw_main_menu(&screen)
    case CharecterSelect:

    }


	// Everything on tracking allocator is valid until end-of-frame.
	free_all(context.temp_allocator)
}

@(export)
game_init_window :: proc(opts:launchOpts.WindowOptions) {
	rl.SetConfigFlags({.WINDOW_RESIZABLE, .VSYNC_HINT})
	rl.InitWindow(1920, 1080, "Odin + Raylib + Hot Reload template!")
	// rl.ToggleFullscreen()
	rl.SetWindowPosition(i32(opts.player-1)*1920,0)
	rl.SetTargetFPS(60)
	rl.SetExitKey(nil)
}

when USE_PROFILING {
    spall_ctx: spall.Context
    buffer_backing: []u8
    @(thread_local) spall_buffer: spall.Buffer  // thread_local if using multiple threads

    @(instrumentation_enter)
    spall_enter :: proc "contextless" (proc_address, call_site_return_address: rawptr, loc: runtime.Source_Code_Location) {
    	spall._buffer_begin(&spall_ctx, &spall_buffer, "", "", loc)
    }
    @(instrumentation_exit)
    spall_exit :: proc "contextless" (proc_address, call_site_return_address: rawptr, loc: runtime.Source_Code_Location) {
    	spall._buffer_end(&spall_ctx, &spall_buffer)
    }
}

@(export)
game_init :: proc(opts:launchOpts.WindowOptions) {
   	when USE_PROFILING {
       	spall_ctx = spall.context_create("profile.spall")  // Creates the .spall file
        buffer_backing = make([]u8, spall.BUFFER_DEFAULT_SIZE)
        spall_buffer = spall.buffer_create(buffer_backing, u32(sync.current_thread_id()))
	}
    default_font = rl.GetFontDefault()

	utf_font := rl.LoadFont("./assets/nishiki-teki-font/NishikiTeki-MVxaJ.ttf")
	g_context = context
	//TODO investigate why we cant move you below the setup of G
	p1_controls := Keyboard {
		up_key = rl.KeyboardKey.W,
		down_key = rl.KeyboardKey.S,
		left_key = rl.KeyboardKey.A,
		right_key = rl.KeyboardKey.D,
		light_key = rl.KeyboardKey.J,
		medium_key = rl.KeyboardKey.K,
		heavy_key = rl.KeyboardKey.L,
	}
	p2_controls := Keyboard {
		up_key = rl.KeyboardKey.UP,
		down_key = rl.KeyboardKey.DOWN,
		left_key = rl.KeyboardKey.LEFT,
		right_key = rl.KeyboardKey.RIGHT,
		light_key = rl.KeyboardKey.J,
		medium_key = rl.KeyboardKey.K,
		heavy_key = rl.KeyboardKey.L,
	}
	// p2_controls := GamePad {
	// 	gamepad = 0,
	// 	up_key = rl.GamepadButton.LEFT_FACE_UP,
	// 	down_key = rl.GamepadButton.LEFT_FACE_DOWN,
	// 	left_key = rl.GamepadButton.LEFT_FACE_LEFT,
	// 	right_key = rl.GamepadButton.LEFT_FACE_RIGHT,
	// 	light_key = rl.GamepadButton.RIGHT_FACE_LEFT,
	// 	medium_key = rl.GamepadButton.RIGHT_FACE_UP,
	// 	heavy_key = rl.GamepadButton.RIGHT_FACE_RIGHT,
	// }
	// p2_controls := Remote {

	// }

	p1 := chars.create_cyberpunk_charecter({-10,0,2,0},200)
	p2 := chars.create_cyberpunk_charecter({10,0,2,0},200)
	old_allocator := context.allocator
	context.allocator = old_allocator
	clay_arena,clay_ctx := render.setup_clay({
		1280,
		720,
	})
	fonts := make([dynamic]render.Raylib_Font)
	append(&fonts,render.Raylib_Font{
	  fontId=0,
	  font=default_font,
	})
	append(&fonts,render.Raylib_Font{
		  fontId=0,
		  font=utf_font,
	})


	model_tmp := rl.LoadModel("assets/tmp/UAL1_Standard.glb")
	animation_count:i32 = 0
	animations := rl.LoadModelAnimations("assets/tmp/UAL1_Standard.glb",&animation_count)
	// does this work
	g = new(Game_Memory)
	g^ = Game_Memory {
        screen = InRound{},
		app_run = true,
		model_tmp = model_tmp,
		animations_count_tmp=animation_count,
		animations_tmp=animations,
		// You can put textures, sounds and music in the `assets` folder. Those
		// files will be part any release or web build.
		clay_arena=clay_arena,
		clay_ctx=clay_ctx,
		world=gk.world_init(p1,p2),
		// network_mannager=network_mannager.?,
		p1_input_mannager=ControlsSettings {
            controls=p1_controls,
            // ControlsSettings = false if opts.player == 1 else true,
            // network_mannager_ptr = &g.network_session,
            delay = 0,
		},
		p2_input_mannager=ControlsSettings {
            controls=p2_controls,
            // ControlsSettings =  false if opts.player == 2 else true,
            // network_mannager_ptr = &g.network_session,
            delay = 0,
		},
		// model_tmp=rl.LoadModel("assets/tmp/test.glb"),
		cam = game_camera(),
		fonts = fonts,
		game_run = false,
		rollback_mannager= {
			local_index=0, // p1
			remote_index=1, // p2
		},
	}
	arena_alocator := vmem.arena_allocator(&g.arena)
	render.set_fonts(&g.fonts)
	rollback.init_rollback_mannager(&g.rollback_mannager,arena_alocator)
	log.info("bruh")
	rollback.save_new_state(&g.rollback_mannager,save_word(g.world,0))
	rollback.save_new_state(&g.rollback_mannager,save_word(g.world,1))
	// network_mannager,err := make_network_mannager(bind_port,"127.0.0.1",target_port,arena_alocator)
	// TODO this is slop fix this
	if g.p1_input_mannager.remote == true {
		session,session_err := make_session(
			opts.bind_port,
			opts.target_ip,
			opts.target_port,
			&g.rollback_mannager.remote_input_queue,
			arena_alocator,
		)
		if session == nil || session_err != nil {
			log.debug("failed to connect")
			return
		}
		g.network_session=session.?
	} else {
	    //todo slop fix me
		session,session_err := make_session(
			opts.bind_port,
			opts.target_ip,
			opts.target_port,
			&g.rollback_mannager.remote_input_queue,
			arena_alocator,
		)
		if session == nil || session_err != nil {
			log.debug("failed to connect")
			return
		}
		g.network_session=session.?
	}
	// if network_mannager == nil || err != nil {
	// 	log.debug("failed to connect")
	// 	return
	// }
	// g.network_mannager=network_mannager.?
	start_network_loop(&g.network_session)
	// last_world_state=gk.serlize_world(g.world)
	// setup the inital world state
	game_hot_reloaded(g)
}

@(export)
game_should_run :: proc() -> bool {
	when ODIN_OS != .JS {
		// Never run this proc in browser. It contains a 16 ms sleep on web!
		if rl.WindowShouldClose() {
			return false
		}
	}

	return g.app_run
}


@(export)
game_shutdown :: proc() {
   	when USE_PROFILING {
       	spall.context_destroy(&spall_ctx)             // Flushes and closes file
        spall.buffer_destroy(&spall_ctx, &spall_buffer)  // Writes buffer to file
        delete(buffer_backing)
	}
	gk.destroy_world(g.world) // we may want to pass world
	rl.UnloadModel(g.model_tmp)
	free(g.clay_arena.memory) // we may want to put this in its own arena
	delete(g.fonts)
	// destory_lobby(&g.network_mannager)
	// free_rollback_state_queue(&g.rollback_mannager)
	end_network_loop(&g.network_session)
	vmem.arena_destroy(&g.arena)
	free(g)
	//destroy spall
}

@(export)
game_shutdown_window :: proc() {
	rl.CloseWindow()
}

@(export)
game_memory :: proc() -> rawptr {
	return g
}

@(export)
game_memory_size :: proc() -> int {
	return size_of(Game_Memory)
}

@(export)
game_hot_reloaded :: proc(mem: rawptr) {
	g = (^Game_Memory)(mem)
	g_context = context
	// log.debug(g)
	// Here you can also set your own global variables. A good idea is to make
	// your global variables into pointers that point to something inside `g`.
}

@(export)
game_force_reload :: proc() -> bool {
	return rl.IsKeyPressed(.F5)
}

@(export)
game_force_restart :: proc() -> bool {
	return rl.IsKeyPressed(.F6)
}

// In a web build, this is called when browser changes size. Remove the
// `rl.SetWindowSize` call if you don't want a resizable game.
game_parent_window_size_changed :: proc(w, h: int) {
	rl.SetWindowSize(i32(w), i32(h))
}
