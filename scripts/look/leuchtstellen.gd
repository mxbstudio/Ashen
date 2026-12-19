## Leuchtstellen in den Gebäudebildern (assets/look/3d/<name>.png, 1024 px), 45. Chat (Max: Laternen und Fenster
## nachts an, wenn jemand drin ist). Je Stelle: Art und Punkte im Bild – "f" Fenster als Parallelogramm in der
## Perspektive der Wand (Ecken oben links, oben rechts, unten links; das dunkle Glas leuchtet), "r" rundes Fenster
## (Ellipse im selben Parallelogramm), "l" Laterne: Rechteck x0, y0, x1, y1 + Fußpunkt fx, fy (wo ihr Pfahl steht),
## "o" Feuer (Ofen, Esse, Kessel): Rechteck x0, y0, x1, y1.
## Neue Bilder: Stellen von Hand ablesen und hier eintragen (LookProp.model liest sie).
const SPOTS := {
	"baeckerei": [["f", 698, 565, 743, 541, 698, 614], ["o", 219, 724, 270, 795]],
	"baeckerei_2": [["f", 659, 538, 698, 532, 659, 593], ["o", 249, 682, 284, 723]],
	"baeckerei_3": [["f", 670, 554, 703, 539, 670, 600], ["o", 288, 687, 327, 726], ["l", 333, 766, 362, 814, 380, 937]],
	"eisenmine_3": [["l", 336, 730, 372, 790, 380, 900]],
	"festplatz_3": [["l", 350, 732, 380, 786, 390, 871]],
	"haus_1": [["f", 685, 459, 720, 445, 685, 504], ["f", 719, 607, 765, 593, 719, 649]],
	"haus_2": [["f", 707, 489, 738, 480, 707, 531]],
	"haus_3": [["f", 661, 444, 691, 437, 661, 482], ["f", 702, 597, 749, 571, 702, 640]],
	"haus_4": [["f", 690, 464, 723, 449, 690, 508], ["f", 725, 609, 767, 597, 725, 657],
		["f", 393, 632, 438, 656, 393, 677]],
	"haus_5": [["f", 674, 452, 705, 449, 674, 500], ["f", 712, 610, 743, 598, 712, 652]],
	"haus_6": [["f", 698, 474, 728, 461, 698, 516], ["f", 736, 616, 780, 594, 736, 657]],
	"heilerstube": [["f", 699, 560, 748, 535, 699, 608]],
	"heilerstube_2": [["f", 654, 546, 690, 526, 654, 599]],
	"heilerstube_3": [["f", 673, 533, 713, 523, 673, 585], ["l", 353, 715, 382, 782, 382, 900]],
	"hof": [["f", 685, 408, 712, 397, 685, 440], ["f", 700, 566, 755, 547, 700, 617]],
	"hof_2": [["f", 642, 451, 666, 438, 642, 483], ["f", 665, 557, 708, 546, 665, 594]],
	"hof_3": [["f", 654, 559, 710, 531, 654, 612], ["l", 888, 640, 906, 676, 897, 722]],
	"holzfaeller": [["f", 700, 581, 748, 557, 700, 628]],
	"holzfaeller_2": [["f", 662, 570, 708, 548, 662, 609]],
	"holzfaeller_3": [["f", 656, 573, 703, 548, 656, 614], ["l", 800, 605, 826, 656, 832, 740]],
	"huehnerstall_3": [["l", 372, 705, 416, 752, 395, 894]],
	"kirche": [["f", 270, 498, 286, 486, 270, 549], ["f", 618, 591, 646, 596, 618, 682],
		["f", 736, 533, 766, 521, 736, 625], ["f", 501, 666, 530, 659, 501, 758]],
	"kirche_2": [["f", 214, 491, 238, 504, 214, 535], ["f", 781, 646, 810, 642, 781, 683]],
	"kirche_3": [["f", 227, 347, 248, 360, 227, 400], ["f", 226, 493, 247, 506, 226, 531],
		["r", 783, 644, 841, 618, 783, 714], ["f", 637, 660, 672, 686, 637, 778], ["l", 60, 687, 86, 738, 72, 782],
		["l", 203, 753, 232, 804, 218, 884], ["l", 264, 797, 293, 848, 279, 928], ["l", 377, 870, 406, 921, 391, 972]],
	"kochstelle": [["o", 323, 776, 366, 814]],
	"kochstelle_2": [["f", 249, 433, 291, 448, 249, 475], ["o", 343, 705, 384, 740]],
	"kochstelle_3": [["l", 493, 682, 519, 741, 539, 867], ["o", 347, 688, 387, 728]],
	"koehlerei": [["f", 598, 501, 650, 480, 598, 545]],
	"koehlerei_2": [["f", 574, 500, 612, 481, 574, 536]],
	"koehlerei_3": [["f", 577, 508, 614, 488, 577, 546], ["l", 359, 696, 401, 761, 381, 897]],
	"kraeutergarten_3": [["l", 346, 698, 383, 752, 383, 895]],
	"obstgarten_3": [["l", 346, 740, 375, 785, 381, 890]],
	"rinderstall": [["f", 733, 591, 754, 587, 733, 626]],
	"rinderstall_2": [["f", 685, 570, 701, 562, 685, 596]],
	"rinderstall_3": [["f", 703, 569, 722, 559, 703, 598], ["l", 360, 693, 394, 750, 376, 886]],
	"sammler": [["f", 690, 573, 744, 555, 690, 620]],
	"sammler_2": [["f", 655, 561, 697, 544, 655, 601], ["f", 372, 531, 415, 549, 372, 573]],
	"sammler_3": [["f", 655, 562, 697, 541, 655, 599], ["l", 356, 759, 381, 812, 394, 893]],
	"schafstall_3": [["l", 367, 686, 406, 751, 380, 875]],
	"schweinestall_3": [["l", 367, 697, 410, 747, 386, 920]],
	"steinbruch_3": [["l", 376, 732, 397, 771, 391, 892]],
	"vorratslager": [["f", 705, 547, 750, 516, 705, 604]],
	"vorratslager_2": [["f", 659, 543, 711, 522, 659, 589]],
	"vorratslager_3": [["f", 659, 541, 706, 520, 659, 593], ["l", 356, 761, 383, 808, 392, 900]],
	"wachstube": [["f", 631, 535, 684, 503, 631, 582]],
	"wachstube_2": [["f", 603, 527, 646, 501, 603, 565]],
	"wachstube_3": [["f", 613, 524, 658, 502, 613, 563], ["l", 335, 710, 368, 787, 373, 899]],
	"werkstatt_2": [["o", 270, 505, 307, 548]],
	"werkstatt_3": [["o", 256, 493, 311, 549], ["l", 349, 750, 376, 799, 385, 896]],
	"zimmerei_3": [["l", 340, 731, 372, 792, 390, 889]],
}


## 52. Chat (Max: Gäste setzen sich an die Tische): Sitzplätze auf den gemalten Bänken, je [Bodenpunkt unter dem Sitz
## x, y, Bodenpunkt unter der Tischmitte x, y] im Bild. LookProp.model legt sie als Punkte an, das Wirtshaus liest sie.
const SEATS := {
	"kochstelle_2": [[163, 772, 228, 728], [210, 795, 268, 748], [335, 868, 398, 832], [383, 892, 440, 852]],
	"kochstelle_3": [[163, 772, 228, 728], [210, 795, 268, 748], [335, 868, 398, 832], [383, 892, 440, 852]],
}


## 52. Chat (Max: Arbeitende besser ins Gebäude einbinden): Arbeitsplatz im Bild, an dem der Erste arbeitet – je
## [Bodenpunkt, wo er steht x, y, Bodenpunkt, wohin er schaut x, y] (Ofenbrett, Kessel, Amboss, Hackklotz …).
const WORK := {
	"baeckerei": [410, 830, 450, 780], "baeckerei_2": [420, 770, 450, 715], "baeckerei_3": [420, 770, 450, 715],
	"eisenmine": [380, 880, 460, 830], "eisenmine_2": [400, 860, 470, 800], "eisenmine_3": [400, 860, 470, 800],
	"heilerstube": [380, 800, 400, 740], "heilerstube_2": [400, 790, 410, 720], "heilerstube_3": [400, 800, 420, 730],
	"holzfaeller": [330, 790, 270, 720], "holzfaeller_2": [430, 760, 380, 690], "holzfaeller_3": [420, 760, 370, 690],
	"kirche": [370, 880, 370, 820], "kirche_2": [380, 860, 380, 800], "kirche_3": [330, 860, 340, 810],
	"kochstelle": [380, 830, 310, 790], "kochstelle_2": [440, 760, 365, 750], "kochstelle_3": [430, 760, 365, 730],
	"koehlerei": [580, 880, 480, 840], "koehlerei_2": [540, 830, 470, 770], "koehlerei_3": [560, 830, 480, 770],
	"kraeutergarten": [560, 780, 480, 740], "kraeutergarten_2": [520, 790, 450, 740],
	"kraeutergarten_3": [520, 800, 450, 750],
	"obstgarten": [420, 830, 460, 760], "obstgarten_2": [440, 800, 470, 740], "obstgarten_3": [450, 790, 470, 720],
	"rinderstall": [420, 770, 400, 650], "rinderstall_2": [420, 720, 400, 600], "rinderstall_3": [420, 720, 400, 600],
	"sammler": [330, 800, 300, 740], "sammler_2": [330, 780, 280, 710], "sammler_3": [360, 760, 320, 700],
	"schafstall": [400, 720, 470, 660], "schafstall_2": [420, 700, 480, 640], "schafstall_3": [420, 700, 480, 640],
	"schweinestall": [440, 760, 500, 690], "schweinestall_2": [430, 740, 480, 670],
	"schweinestall_3": [430, 720, 480, 650],
	"huehnerstall": [380, 720, 440, 680], "huehnerstall_2": [420, 720, 480, 690], "huehnerstall_3": [420, 720, 480, 690],
	"steinbruch": [300, 760, 350, 690], "steinbruch_2": [340, 760, 400, 690], "steinbruch_3": [380, 720, 470, 640],
	"vorratslager": [330, 760, 260, 700], "vorratslager_2": [420, 780, 360, 730], "vorratslager_3": [360, 790, 300, 740],
	"werkstatt": [420, 720, 500, 660], "werkstatt_2": [410, 750, 470, 700], "werkstatt_3": [380, 770, 440, 700],
	"zimmerei": [360, 790, 340, 700], "zimmerei_2": [400, 760, 380, 670], "zimmerei_3": [400, 760, 380, 670],
}


## 16.12. (Max: Gebäude sofort erkennen): Erkennungszeichen je Bild, laufen immer (auch ohne Arbeiter) – je
## [Art, x, y, Größe] im Bild. Arten: Teilchen "rauch", "qualm", "dampf", "dunst", "funken", "pollen"; Leuchten
## "glut", "kraut"; "pilze" (türkis wie die Nahrungsstellen). Gebaut in LookProp._add_marks.
const MARKS := {
	"altar": [["glut", 546, 393, 0.6]], "altar_2": [["glut", 538, 398, 0.6]], "altar_3": [["glut", 554, 347, 0.6]],
	"sammler": [["pilze", 258, 692, 1.2], ["pilze", 305, 720, 1.2], ["pilze", 357, 750, 1.2], ["pilze", 325, 592, 0.8],
		["pilze", 368, 640, 0.8]],
	"sammler_2": [["pilze", 145, 605], ["pilze", 182, 620], ["pilze", 270, 520, 0.8], ["pilze", 305, 670], ["pilze", 345, 685],
		["pilze", 388, 705], ["pilze", 770, 730, 1.4]],
	"sammler_3": [["pilze", 145, 605], ["pilze", 185, 625], ["pilze", 225, 645], ["pilze", 310, 662], ["pilze", 350, 685],
		["pilze", 385, 712], ["pilze", 772, 732, 1.3], ["pilze", 622, 813, 1.3]],
	"baeckerei": [["glut", 245, 760], ["rauch", 490, 120]],
	"baeckerei_2": [["glut", 266, 702], ["rauch", 350, 640]],
	"baeckerei_3": [["glut", 307, 706], ["rauch", 350, 635]],
	"koehlerei": [["qualm", 455, 698], ["glut", 455, 712, 0.8]],
	"koehlerei_2": [["qualm", 455, 660], ["glut", 455, 672, 0.8]],
	"koehlerei_3": [["qualm", 470, 660], ["glut", 470, 672, 0.8]],
	"heilerstube": [["kraut", 430, 730], ["rauch", 660, 262]],
	"heilerstube_2": [["kraut", 440, 690], ["pollen", 220, 580], ["rauch", 630, 280]],
	"heilerstube_3": [["kraut", 440, 700], ["kraut", 610, 760, 0.8], ["pollen", 220, 580], ["rauch", 640, 275]],
	"kraeutergarten": [["pollen", 400, 660, 1.5]],
	"kraeutergarten_2": [["pollen", 450, 670, 1.5]],
	"kraeutergarten_3": [["pollen", 520, 680, 1.5], ["pollen", 250, 710]],
	"werkstatt_2": [["funken", 288, 525, 0.6], ["rauch", 362, 235]],
	"werkstatt_3": [["funken", 283, 520, 0.6], ["rauch", 372, 235]],
}
