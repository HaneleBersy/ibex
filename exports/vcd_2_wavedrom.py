import argparse
import os
import json
import re


# Add a signal
def add_signal(name):
    table["signal"].append(name)

# Add a signal to the filter
def add_filter(name):
    table["filter"].append(name)

# Add replacement values
def add_replace(name, replacements):
    table["replace"][name] = replacements

# Add a clock
def add_clock(name):
    table["clocks"].append(name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(
        description="VCD to Wavedrom JSON Conversion"
    )
    parser.add_argument("--in_vcd", required=True, type=str)
    parser.add_argument("--offset", required=True, type=int)
    parser.add_argument("--maxtime", required=True, type=int)
    parser.add_argument("--out_json", required=True, type=str)
    args = parser.parse_args()

    in_vcd = args.in_vcd
    offset = args.offset
    maxtime = args.maxtime
    out_json = args.out_json

#     # --- automated build of json_config file based on the input .vcd --- #
    
#     # -> Create a temporary output json to extract the signal names
#     os.system('python -m vcd2wavedrom.vcd2wavedrom -i ' + in_vcd + ' > temp.json')
    
#     with open('temp.json', "r") as f:
#         # -> Extract the signal names from temp.json
#         temp_json = json.load(f)
   
#    # -> Create the json_conf file
#     table = {
#         "signal": {},
#         "filter": [],
#         "replace": {},
#         "offset": offset5,
#         "samplerate": 10,
#         "clocks": [],
#         "maxtime": 100
#     }
   
    os.system('python -m vcd2wavedrom.vcd2wavedrom -i ' + in_vcd + ' -z 2 -f ' + str(offset) + ' -t ' + str(maxtime) + ' > temp_json.json' )

    # open the out_json and trim the signal names to the strict necessary
    specific_string = "u_ibex_core"

    with open("temp_json.json", "r") as infile, open(out_json, "w") as outfile:
        for line in infile:

                def replace_pattern(match):
                    pattern = match.group(1)

                    if specific_string in pattern:
                        parts = pattern.split(".")
                        index = parts.index(specific_string)
                        return '"' + ".".join(parts[index:]) + '"'

                    return match.group(0)

                import re
                line = re.sub(r'"([^"]*)"', replace_pattern, line)

                outfile.write(line)
    
    os.remove("temp_json.json")

