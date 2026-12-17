package game

@(require)import "core:net"
import "core:log"
import "core:time"
import gk "./game_kernel"
import "./utils"
import "core:thread"
import "base:runtime"
import "core:encoding/cbor"
import "./netcode"
NetworkMessage :: struct {
    packet_version:u8,
    acced_packets_last_frame:bit_set[0..<netcode.ACK_WINDOW; u32], // TODO this could be acced last frame or across have to figure this out
    frame:int,
    message_type:MessageType,
    // game_check_sum:u32, // todo check me
}


//IDEAS FOR ROLLBACK 2
// each frame includes a list of pacs that they have acked
// that way we dont need to send a seprate ack packeta
MessageType :: union #no_nil {
    RequestGameStart,
    AcceptGameStart,
    SetStartTime,
    SendInput,
    EndSession,
}
RequestGameStart :: struct {
    character:u8,
    now:time.Time,
}

AcceptGameStart :: struct {
	character:u8,
	now:time.Time,
}

SetStartTime :: struct {
	start_time:time.Time,
}

SendInput :: struct {
    input:gk.Input,
}

AckPacket :: struct {} // todo see what we need to send with the acc

EndSession :: struct {}



LobbyCreateError :: enum {
	InvalidBindAddr,
	InvalidAddress,
	SocketBindErr,
	FailedToMakeReliableUdp,
}
MESSAGE_VERSION :: 0
MAX_ROLLBACK_WINDOW :: 20
MAX_NETWORK_WINDOW :: MAX_ROLLBACK_WINDOW * 2 // we should figure this out
SessionMannager :: struct {
    udp:netcode.ReliableUdpMannager(NetworkMessage),
    other_player_connected:bool,
    //ptr because we dont want to  store this in the network mannager
    remote_input_queue:^utils.RingBuffer(MAX_NETWORK_WINDOW,gk.InputWithFrame),
    should_run:bool,
    game_start_sent_at:time.Time,
   	thread: ^thread.Thread,
}


make_session :: proc(
    bind_port:int,
    target_ip:string,
    target_port:int,
    remote_input_queue:^utils.RingBuffer(MAX_NETWORK_WINDOW,gk.InputWithFrame),
    allocator:runtime.Allocator,
) -> (Maybe(SessionMannager),LobbyCreateError) {
    udp_mannager,err := netcode.make_reliable_mannager(
        NetworkMessage,
        bind_port,
        target_ip,
        target_port,
        10, // max before resend
        encode_message,
        decode_message,
    )
    if err != nil {
        return nil,LobbyCreateError.FailedToMakeReliableUdp
    }
    mannager := SessionMannager {
        udp=udp_mannager,
        remote_input_queue=remote_input_queue,
        other_player_connected=false,
        should_run=false,
        game_start_sent_at=time.now(),
        thread=nil,
    }
    return mannager, nil
}
//we put this here so we dont get decay of a stack pointer.
start_network_loop :: proc(mannager:^SessionMannager) {
   	thread := thread.create_and_start_with_poly_data(mannager,recv_network_loop)
    mannager.should_run=true
    mannager.thread = thread
}

end_network_loop :: proc(mannager:^SessionMannager) {
    mannager.should_run = false
    if mannager.thread != nil {
        thread.destroy(mannager.thread)
    }
}

//TODO we definently have bugs

//TODO we need to add rift correction
//

//this should be in another thread
recv_network_loop :: proc(mannager:^SessionMannager) {
	context.logger = g_context.logger
	// make this not fixed
    // log.debug("started listening for messages")
    net.set_blocking(mannager.udp.socket,false)
    for mannager.should_run {
        msg:= NetworkMessage {}
        // log.debug("waiting for next message")
        bytes_rcved, err  := netcode.recv_packet(mannager.udp,&msg)
        if err != nil {
            log.warn(err)
            //todo just skip for now
            continue
        }
        if bytes_rcved == 0 {
            continue
        }

		switch state in msg.message_type {
		//TODO game start not working of we packet loss
		case RequestGameStart:
			//todo we have bugs here player 1 is never sending game MAX_INPUTS
			//
            now := time.now()
            send_msg := NetworkMessage {
                packet_version=MESSAGE_VERSION,
				frame=1,
	            message_type=AcceptGameStart {
					character=0,
					now=now,
				},
            }
            // log.debug(send_msg)
            netcode.send_message(&mannager.udp,send_msg,1)
		case AcceptGameStart:

		    log.debug("accepted game start")
			g.game_run = true
			remote_now := state.now
   			now := time.now()
      		start_time := time.time_add(now,time.Second * 3)
            send_msg := NetworkMessage {
			   	packet_version=MESSAGE_VERSION,
			    frame=1,
			    message_type=SetStartTime {
					start_time=start_time,
				},
			}
			log.debug(remote_now)
            log.debug(send_msg)
            g.start_time = start_time
            netcode.send_message(&mannager.udp,send_msg,1)
		case SetStartTime:
			g.game_run = true
			g.start_time = state.start_time
			log.debug(state.start_time)
			g.game_run = true
		case SendInput:
            log.debug("start got input ------------")
			input:=gk.InputWithFrame {
                frame=msg.frame,
                input=state.input,
            }
            log.debug(input)
            // log.debug("remote read index",mannager.remote_input_queue.read_index,"write index",mannager.remote_input_queue.inner.index)
            utils.ring_push(mannager.remote_input_queue,input)
            log.debug("end got input ------------")
			//conform input
		case EndSession:
		    log.debug("end session")
        }
	    if err != nil {
	   		continue // love the continue here
	    }
        //TODO read the acked packets
        //should I ack here
        for i:=0;i<netcode.ACK_WINDOW;i+=1 {
        	if i in msg.acced_packets_last_frame {
         		netcode.ack_msg_at_slot(&mannager.udp,i) // todo figure out were it is in the window
         	}
        }


		free_all(context.temp_allocator)
    }
}

encode_message :: proc(msg:NetworkMessage) -> []byte {
    data,err := cbor.marshal_into_bytes(msg, cbor.ENCODE_FULLY_DETERMINISTIC,context.temp_allocator)
    if err != nil {
        log.error(err)
        return {}
    }
    return data
}


decode_message :: proc(data:[]byte) -> (NetworkMessage,bool) {
    msg:NetworkMessage = {}
    err := cbor.unmarshal_from_bytes(data,&msg)
    if err != nil {
        return NetworkMessage{},true
    }
    return msg,false
}
