# Live travel planner: writes data/<layout>/*.tsv, the galaxy map tables the planner reads, from full 2DA dumps.
#
#   python3 -I make_data.py <dump folder> <data folder>
#
# The dump folder holds tab-separated dumps of LE1's galaxy map 2DAs (lectool 2da output, first line the column names):
#   van_Planet.tsv van_System.tsv van_Cluster.tsv van_Relay.tsv        Engine.pcc from the game's backup (no mods)
#   inst_Planet.tsv inst_System.tsv inst_Cluster.tsv inst_Relay.tsv    Engine.pcc as installed (LE1CP + Spectre
#                                                                     Expansion Mod + Pinnacle Station restored)
#   unc_Planet.tsv unc_System.tsv                                     Bring Down the Sky's DLC_UNC tables (always in LE1)
# It keeps only the columns the planner and the crossing signature read, in the dump's own row order (the order the
# game's merged table has, which the signature follows). Two layouts come out: "vanilla" (van + unc) and "sem"
# (inst + unc). Same input, same bytes.
import csv
import os
import sys

COLUMNS = {
    'Planet': ['ROW', 'Label', 'System', 'X', 'Y', 'NameText', 'ActiveWorld', 'Scale', 'OrbitRing', 'SystemLevelType',
               'PlanetLevelType', 'VisibleConditional', 'VisibleFunction', 'VisibleParameter', 'UsableConditional',
               'UsableFunction', 'UsableParameter'],
    'System': ['ROW', 'Label', 'Cluster', 'X', 'Y', 'NameText', 'Scale', 'VisibleConditional', 'VisibleFunction',
               'VisibleParameter', 'UsableConditional', 'UsableFunction', 'UsableParameter'],
    'Cluster': ['ROW', 'Label', 'X', 'Y', 'NameText', 'VisibleConditional', 'VisibleFunction', 'VisibleParameter',
                'UsableConditional', 'UsableFunction', 'UsableParameter'],
    'Relay': ['ROW', 'StartCluster', 'EndCluster'],
}
LAYOUTS = {'vanilla': 'van', 'sem': 'inst'}
EXTRA = {'Planet': 'unc', 'System': 'unc'}


def read(path):
    with open(path, newline='', encoding='utf-8', errors='replace') as f:
        return list(csv.DictReader(f, delimiter='\t'))


def main():
    if len(sys.argv) != 3:
        sys.exit('usage: python3 -I make_data.py <dump folder> <data folder>')
    src, dst = sys.argv[1], sys.argv[2]
    for layout, prefix in LAYOUTS.items():
        out = os.path.join(dst, layout)
        os.makedirs(out, exist_ok=True)
        for table, cols in COLUMNS.items():
            rows = read(os.path.join(src, f'{prefix}_{table}.tsv'))
            if table in EXTRA:
                rows += read(os.path.join(src, f'{EXTRA[table]}_{table}.tsv'))
            with open(os.path.join(out, f'{table}.tsv'), 'w', newline='', encoding='utf-8') as f:
                f.write('\t'.join(cols) + '\n')
                for r in rows:
                    f.write('\t'.join((r.get(c) or '').replace('\t', ' ') for c in cols) + '\n')
            print(layout, table, len(rows), 'rows')


if __name__ == '__main__':
    main()
