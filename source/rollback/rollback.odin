package rollback
import gk "../game_kernel"
import "../utils"

State :: struct($CU:typeid) {
    world_state:gk.SerlizedWorld(CU),
    frame_number:int,
    hash:u64 // some other type
}

MAX_ROLLBACK_FRAMES_STORED :: 20

RollbackMannager ::struct($CU:typeid) {
    state_buffer: utils.FrameTrackedBuffer(MAX_ROLLBACK_FRAMES_STORED,State(CU)),
    input_handler:input_handler,
    run_frame: proc(inputs:[2]gk.InputWithFrame,last_state:State(CU)) -> State 
}


save_current_world_state :: proc(queue:^RollbackMannager($CU),world:gk.World(CU),frame:int) {
	serlized_state,hash := gk.serlize_world(g.world,allocator)
	state := State {
		world_state=serlized_state,
		frame_number=frame_number,
		hash=hash
	}
	utils.insert_at_frame(queue.buffer,state,frame)
    //todo pop the state
}

load_world_state :: proc() {

}

// get local input
// handle_rollback
run_rollback :: proc(rollback_manager:^RollbackMannager($CU),current_frame:int, local_input:gk.Input) -> (remote_input:gk.Input,new_state:State(CU)) {
    add_local_input(rollback_manager.input_handler,current_frame,local_input)
    incorect_frame := drain_remote_input_queue()
    state := resimulate(rollback_manager,incorect_frame,incorect_frame,current_frame)
    remote_input := get_remote_input(rollback_manager.input_handler)
    return remote_input,state
}

resimulate :: proc(rollback_manager:^RollbackMannager($CU),rollback_frame:int,current_frame:int) {
    if frame == 0 {
        // is this smart
        return utils.get_at_frame(rollback_manager.state_buffer)
    }
    //
}
