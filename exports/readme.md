The python script vcd_2_wavedrom.py executes a shell command. It calls the python tool vcd2wavedrom:
.vcd -> [ vcd 2 wavedrom w/ json_config file ] -> .json

To call the script in command line, execute:

python vcd_2_wavedrom.py --in_vcd=stalling_ID_stage/rb_id_stall.vcd --offset=68 --maxtime=94 --out_json=stalling_ID_stage/stalling_ID_stage.json

