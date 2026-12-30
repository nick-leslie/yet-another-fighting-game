package rollback
import gk "../game_kernel"
import "../utils"

// we could make this more generic
RollbackState :: struct($CU:typeid) {
    world_state:gk.SerlizedWorld(CU),
    frame_number:int,
    inputs:[2]gk.Input,
    hash:u64 // some other type
}

MAX_ROLLBACK_FRAMES_STORED :: 20

RollbackMannager ::struct($CU:typeid) {
    state_buffer: utils.FrameTrackedBuffer(MAX_ROLLBACK_FRAMES_STORED,RollbackState(CU)),
    input_handler:input_handler,
    run_frame: proc(inputs:[2]gk.InputWithFrame,last_state:RollbackState(CU),frame:int) -> RollbackState,
    remote_session:NetworkSession,
}


save_current_world_state :: proc(queue:^RollbackMannager($CU),world:gk.World(CU),frame:int) {
	serlized_state,hash := gk.serlize_world(g.world,allocator)
	state := RollbackState {
		world_state=serlized_state,
		frame_number=frame_number,
		hash=hash
	}
	utils.insert_at_frame(queue.buffer,state,frame)
}

load_world_state :: proc() {

}

// get local input
// handle_rollback
run_rollback_and_get_remote_input :: proc(rollback_manager:^RollbackMannager($CU),current_frame:int, local_input:gk.Input) -> (remote_input:gk.Input,new_state:RollbackState(CU)) {
    add_local_input(rollback_manager.input_handler,current_frame,local_input)
    incorect_frame := drain_remote_input_queue_and_correct_buffer()
    state := resimulate(rollback_manager,incorect_frame,current_frame)
    remote_input := get_remote_input(rollback_manager.input_handler)
    return remote_input,state
}

//so the goal
// run rollback/get remote input
// run game
// increment frame counter

//goes back N frames and resimulates all of them
resimulate :: proc(rollback_manager:^RollbackMannager($CU),current_resimulated_frame:int,target_frame:int) -> RollbackState(CU){
    // assert(target_frame < current_resimulated_frame,"you cant rollback into the future... yet")
    old_state := utils.get_at_frame(rollback_manager.state_buffer,current_resimulated_frame)
    inputs := {
        utils.get_at_frame(rollback_manager.input_handler.input_buffers[0],current_resimulated_frame),
        utils.get_at_frame(rollback_manager.input_handler.input_buffers[1],current_resimulated_frame)
    }
    new_state := rollback_manager.run_frame(inputs,old_state)
    utils.insert_at_frame(new_state,current_resimulated_frame)
    if current_resimulated_frame == target_frame {
        // breaks the rollback
        // is this smart
        return utils.get_at_frame(rollback_manager.state_buffer,target_frame)
    }
    return resimulate(rollback_manager,current_resimulated_frame-1,target_frame)
    //
}
