# The 1.0.0 gallery, description images and social preview from in-game shots of 4 Dec 2026
# (English client, icon 88, bar 24, texts 140 %; names blurred). Shots are not in the repository.
# Usage: python3 tools/gallery_1_0.py <work dir>/   (shots/<name>.png in, out/*.png out)
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gallery as g

A = (895, 215, 1475, 380)          # icons, bar, regen, time to full and mana text (shots by the sea)
B = (870, 215, 1500, 380)          # the same with two or three icons
F = (450, 135, 845, 215)           # the game's player frame with the bar laid over its mana
BLUR = ((531, 154, 655, 172),)      # character name on the player frame (estimated, check on a rebuild)
NAMES = ((603, 527, 753, 571),)     # character names in the profiles window (estimated, check on a rebuild)


def bar(y0, y1):
    return (895, y0, 1475, y1)


R = bar(321, 375)
im = g.shot('s1.png', A, 1.5)
g.make('01_never_waste_a_mana_potion.png', ('Never waste', 'a mana potion'),
       'It lights up when it fits your missing mana.', [(im, '')], hero=True, top=320)
g.social(im)
g.make('02_right_potion_for_missing_mana.png', 'The right potion for your missing mana',
       'Slightly down: a small one. Low: a strong one.',
       [(g.shot('s2a.png', A, 1.25), 'Slightly down:\nsmall potion'), (g.shot('s2b.png', A, 1.25), 'Low:\nstrong potion')], top=170)
g.make('03_see_what_your_cast_costs.png', 'See what your cast costs',
       'The darker end of the bar is what this spell takes.', [(g.shot('s3.png', (895, 215, 1475, 430), 1.45), '')], top=185)
g.make('04_five_second_rule.png', 'Five-second rule at a glance',
       'Gold strip and seconds after every spell, then your regen runs again.',
       [(g.shot('171808.png', A, 1.25), 'Right after\na spell'), (g.shot('171812.png', A, 1.25), '5 s later:\nfull regen')], top=170)
g.make('05_fits_your_ui.png', 'Fits your UI', 'Only markers, laid over the mana bar of your own player frame.',
       [(g.shot('221938.png', F, 2.2, BLUR), 'Right after\na spell'), (g.shot('221948.png', F, 2.2, BLUR), 'Then')], top=180)
g.make('06_live_mana_regen.png', 'Your regen, live in every fight',
       'Blessing and totem as "+". Green when it is up, red when it is down.',
       [(g.shot('171812.png', R, 1.25), 'Normal'), (g.shot('171913.png', R, 1.25), 'Drinking'),
        (g.shot('172231.png', bar(321, 380), 1.25), 'In a fight:\nblessing "+"'),
        (g.shot('185015.png', R, 1.25), 'Resurrection\nSickness')], top=170)
g.make('07_time_to_full_mana.png', 'Know when you can pull',
       '"full in ~19 s" while you drink, and "Drink" when you should.',
       [(g.shot('171913.png', R, 1.3), 'While you\ndrink'), (g.shot('172231.png', bar(321, 380), 1.3), 'In a fight\n(estimate)'),
        (g.shot('171853.png', bar(321, 385), 1.3), 'Low mana,\nnot drinking')], top=175)
g.make('08_your_own_mana_spells.png', 'Your own mana spells too',
       'Evocation, Innervate, Mana Tide, Life Tap and more, at their own threshold.',
       [(g.shot('190321.png', B, 1.45), 'Inner Focus next to the potion')], top=200)
g.make('09_see_it_coming.png', 'See it coming', 'Grey with a countdown, then it lights up.',
       [(g.shot('190509.png', B, 1.2), '4 s left'), (g.shot('191010.png', (870, 215, 1500, 330), 1.2), 'Ready')], top=170)
g.make('10_settings.png', 'Settings that explain themselves', 'Hover any option for a short explanation. 9 languages.',
       [(g.shot('190633.png', (410, 430, 1290, 900), 0.97), '')], top=165)
g.make('11_items_and_profiles.png', 'Your items, your profiles', "Switch items off, copy another character's settings.",
       [(g.shot('190701.png', (540, 200, 1160, 810), 0.77), ''), (g.shot('190651.png', (580, 380, 1120, 640), 1.0, NAMES), '')], top=165)
