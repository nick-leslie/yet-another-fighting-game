package rollback
import gk "../game_kernel"
import "../utils"

State :: struct($CU:gk) {
    world_state:gk.SerlizedWorld(CU),
    frame_number:int,
    hash:u64 // some other type
}

RollbackMannager ::struct($CU:typeid) {
	buffer: utils.FrameTrackedBuffer(State(CU)),
	p1_input_mannager:^InputMannager,
    p2_input_mannager:^InputMannager,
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
