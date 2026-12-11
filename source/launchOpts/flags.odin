package launchOpts


// this package is flags for launching the exe

modes :: enum {
	game,
	editor,
}

LaunchOptions :: struct {
	instance_count: int `args:"name=instances" usage:"used to set how many instances we want"`,
	mode:modes `usage:"used to set how many instances we want"`,
	player:int `args:"" usage:"set player number if instances this wont do anything"`,
	//todo set log level here
	profile:bool`usage:"do you need profiling code"`,
}
