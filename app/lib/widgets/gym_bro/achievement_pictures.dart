/// The picture of each achievement, as the owner picked it: shapes a hundred
/// across, in the little of SVG that [Drawing] reads.
library;

const achievementPictures = <String, String>{
  'n00b': '''
<circle cx="50" cy="50" r="47" fill="#9ED3F0"/>
<rect x="0" y="76" width="100" height="30" rx="0" fill="#3D8B4A"/>
<circle cx="50" cy="46" r="17" fill="#FFC83D"/>
<circle cx="44" cy="42" r="2" fill="#111111"/>
<circle cx="56" cy="42" r="2" fill="#111111"/>
<path d="M46 48H54L50 54Z" fill="#FF6A1F"/>
<rect x="33" y="32" width="34" height="5" rx="2" fill="#C8281E"/>
<path d="M35 54L24 42M65 54L76 42" stroke="#FFC83D" stroke-width="5"/>
<rect x="8" y="36.6" width="84" height="2.8" rx="1" fill="#BDBDBD"/>
<rect x="11" y="26" width="6" height="24" rx="2" fill="#111111"/>
<rect x="83" y="26" width="6" height="24" rx="2" fill="#111111"/>
<path d="M28 56L35 63L42 55L50 64L58 55L65 63L72 56Q74 84 50 84Q26 84 28 56Z" fill="#ffffff" stroke="#111111" stroke-width="2"/>
''',
  'gainz': '''
<circle cx="50" cy="50" r="47" fill="#2FB08C"/>
<g transform="translate(48 62) rotate(0) scale(1.9)">
<path d="M-17 12L-17 0Q-6 -16 4 -4L6 -16Q4 -24 11 -24Q19 -24 17 -15L15 4Q14 12 4 12Z" fill="#FFC83D" stroke="#111111" stroke-width="2"/>
<path d="M5 -21L11 -20M-8 0Q-3 -5 2 -1" stroke="#111111" stroke-width="1.5"/>
</g>
<path d="M17 60Q36 22 55 48" stroke="#C8281E" stroke-width="3" stroke-dasharray="4 5"/>
<text x="33" y="31" font-size="13" fill="#ffffff" text-anchor="middle">+10%</text>
''',
  'diverse_gainz': '''
<circle cx="50" cy="50" r="47" fill="#D94F8C"/>
<path d="M30 92L30.5 78Q22 72 17 62L9.5 51Q6 45 11 42Q16 39.5 20 45L30 57L29.5 31Q29.5 25 35 25Q40.5 25 40.5 31L41.5 48L41.5 23Q41.5 17 47 17Q52.5 17 52.5 23L53 48L53.5 27Q53.5 21 59 21Q64.5 21 64.5 27L64.5 51L65.5 37Q66 31 71 31Q76.5 31.5 76 38L74 66Q73 76 68 81L68 92Z" fill="#FFC83D" stroke="#111111" stroke-width="2.2"/>
<path d="M34 68Q44 60 56 64M39 80Q36 70 44 64" stroke="#D79B12" stroke-width="1.8"/>
<rect x="29.6" y="30" width="10.8" height="3" rx="0" fill="#C8281E"/>
<g transform="translate(35 37.5) scale(0.82)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
<rect x="41.6" y="22" width="10.8" height="3" rx="0" fill="#3C5FB0"/>
<g transform="translate(47 29.5) scale(0.82)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.3"/>
</g>
<rect x="53.6" y="26" width="10.8" height="3" rx="0" fill="#3D8B4A"/>
<g transform="translate(59 33.5) scale(0.82)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
<rect x="65.6" y="36.5" width="10.8" height="3" rx="0" fill="#FF6A1F"/>
<g transform="translate(71 44) scale(0.82)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.3"/>
</g>
<g transform="rotate(-36 15 48)">
<rect x="9.6" y="45" width="10.8" height="3" rx="0" fill="#6B3FA0"/>
<g transform="translate(15 52.5) scale(0.82)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.3"/>
</g>
</g>
''',
  'bucket_gainz': '''
<circle cx="50" cy="50" r="47" fill="#FFC83D"/>
<path d="M24 46Q50 12 76 46" stroke="#111111" stroke-width="3"/>
<path d="M26 60H12V42M74 60H88V42" stroke="#BDBDBD" stroke-width="8"/>
<circle cx="12" cy="40" r="6" fill="#BDBDBD"/>
<circle cx="88" cy="40" r="6" fill="#BDBDBD"/>
<path d="M22 46H78L70 90H30Z" fill="#BDBDBD"/>
<rect x="19" y="42" width="62" height="8" rx="3" fill="#DDDDDD"/>
<circle cx="42" cy="62" r="2.5" fill="#111111"/>
<circle cx="58" cy="62" r="2.5" fill="#111111"/>
<path d="M41 70Q50 79 59 70" stroke="#111111" stroke-width="2.5"/>
<path d="M36 57L45 58M64 57L55 58" stroke="#111111" stroke-width="2.5"/>
''',
  'streaker': '''
<circle cx="50" cy="50" r="47" fill="#CDEBF7"/>
<path d="M40 76L30 86M58 76L70 84" stroke="#111111" stroke-width="3"/>
<g transform="translate(30 88) scale(1 1)">
<path d="M-4 -4H1L7 0Q9 3 7 4H-4Z" fill="#C8281E"/>
<rect x="-4" y="3" width="12" height="2" rx="1" fill="#ffffff"/>
</g>
<g transform="translate(71 86) scale(1 1)">
<path d="M-4 -4H1L7 0Q9 3 7 4H-4Z" fill="#C8281E"/>
<rect x="-4" y="3" width="12" height="2" rx="1" fill="#ffffff"/>
</g>
<path d="M32 14Q44 24 34 36Q26 48 36 60Q42 70 36 80H62Q68 70 60 60Q52 48 60 36Q70 24 60 14Z" fill="#D9563F"/>
<path d="M41 15Q53 25 43 37Q35 48 45 60Q50 70 45 79" stroke="#FBE3D2" stroke-width="5"/>
<path d="M53 15Q64 25 54 37Q46 48 55 60Q60 70 55 79" stroke="#FBE3D2" stroke-width="3"/>
<circle cx="42" cy="42" r="2.3" fill="#111111"/>
<circle cx="52" cy="42" r="2.3" fill="#111111"/>
<path d="M42 50Q47 55 52 50" stroke="#111111" stroke-width="2"/>
<path d="M32 52L20 46M60 52L74 44" stroke="#111111" stroke-width="3"/>
''',
  'kilostreaker': '''
<circle cx="50" cy="50" r="47" fill="#2FB08C"/>
<path d="M4 40H20" stroke="#ffffff" stroke-width="3"/>
<path d="M4 52H20" stroke="#ffffff" stroke-width="3"/>
<path d="M4 64H20" stroke="#ffffff" stroke-width="3"/>
<path d="M46 74L36 84M60 74L72 80" stroke="#111111" stroke-width="4"/>
<g transform="translate(35 88) scale(1 1)">
<path d="M-4 -4H1L7 0Q9 3 7 4H-4Z" fill="#C8281E"/>
<rect x="-4" y="3" width="12" height="2" rx="1" fill="#ffffff"/>
</g>
<g transform="translate(74 83) scale(1 1)">
<path d="M-4 -4H1L7 0Q9 3 7 4H-4Z" fill="#C8281E"/>
<rect x="-4" y="3" width="12" height="2" rx="1" fill="#ffffff"/>
</g>
<path d="M34 38H70L78 76H26Z" fill="#111111"/>
<rect x="44" y="26" width="16" height="14" rx="5" stroke="#111111" stroke-width="5"/>
<text x="52" y="69" font-size="15" fill="#ffffff" text-anchor="middle">1kg</text>
<circle cx="45" cy="50" r="3" fill="#ffffff"/>
<circle cx="59" cy="50" r="3" fill="#ffffff"/>
<circle cx="46.5" cy="50" r="1.4" fill="#111111"/>
<circle cx="60.5" cy="50" r="1.4" fill="#111111"/>
''',
  'megastreaker': '''
<circle cx="50" cy="50" r="47" fill="#FF6A1F"/>
<rect x="26" y="34" width="42" height="48" rx="5" fill="#ffffff"/>
<path d="M68 44Q86 44 84 58Q82 70 68 70" stroke="#ffffff" stroke-width="6"/>
<text x="47" y="52" font-size="16" fill="#C8281E" text-anchor="middle">#1</text>
<text x="47" y="64" font-size="8.5" fill="#111111" text-anchor="middle">STREAK</text>
<text x="47" y="74" font-size="8.5" fill="#111111" text-anchor="middle">KID</text>
<path d="M38 28Q34 22 38 16M48 28Q44 22 48 16M58 28Q54 22 58 16" stroke="#ffffff" stroke-width="3"/>
''',
  'gigastreaker': '''
<circle cx="50" cy="50" r="47" fill="#141B3C"/>
<circle cx="50" cy="50" r="17" fill="#FFC83D"/>
<circle cx="44" cy="47" r="2" fill="#111111"/>
<circle cx="56" cy="47" r="2" fill="#111111"/>
<path d="M43 54Q50 61 57 54" stroke="#111111" stroke-width="2.5"/>
<rect x="33" y="39" width="34" height="5" rx="2" fill="#C8281E"/>
<ellipse cx="50" cy="50" rx="40" ry="28" stroke="#ffffff" stroke-width="1.5" stroke-dasharray="3 4"/>
<circle cx="77" cy="34" r="8" fill="#3C5FB0"/>
<path d="M72 31Q77 26 81 31Q79 36 74 35Z" fill="#3D8B4A"/>
<path d="M73 24L68 19M81 24L86 19" stroke="#FFC83D" stroke-width="2.5"/>
<g transform="translate(77 20) scale(0.75)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<circle cx="20" cy="24" r="1.2" fill="#ffffff"/>
<circle cx="30" cy="80" r="1.2" fill="#ffffff"/>
<circle cx="66" cy="84" r="1" fill="#ffffff"/>
''',
  'moon': '''
<circle cx="50" cy="50" r="47" fill="#9ED3F0"/>
<rect x="0" y="78" width="100" height="30" rx="0" fill="#8C8C86"/>
<path d="M10 38L50 14L90 38V80H10Z" fill="#F4EAD0" stroke="#111111" stroke-width="2"/>
<circle cx="50" cy="28" r="4.5" fill="#9ED3F0" stroke="#111111" stroke-width="1.5"/>
<path d="M50 23.5V32.5M45.5 28H54.5" stroke="#111111" stroke-width="1"/>
<rect x="20" y="44" width="60" height="36" rx="0" fill="#111111"/>
<rect x="22" y="54" width="72" height="24" rx="4" fill="#E8A23A" stroke="#A9661A" stroke-width="2"/>
<circle cx="32.8" cy="70.32" r="1.3" fill="#A9661A"/>
<circle cx="27.76" cy="60.72" r="1" fill="#FFD27A"/>
<circle cx="47.2" cy="61.2" r="1.3" fill="#A9661A"/>
<circle cx="42.16" cy="71.28" r="1" fill="#FFD27A"/>
<circle cx="61.6" cy="70.32" r="1.3" fill="#A9661A"/>
<circle cx="56.56" cy="60.72" r="1" fill="#FFD27A"/>
<circle cx="76" cy="61.2" r="1.3" fill="#A9661A"/>
<circle cx="70.96" cy="71.28" r="1" fill="#FFD27A"/>
<circle cx="86.8" cy="70.32" r="1.3" fill="#A9661A"/>
<circle cx="81.76" cy="60.72" r="1" fill="#FFD27A"/>
<rect x="18" y="38" width="64" height="7" rx="1" fill="#BDBDBD"/>
<path d="M18 41.5H82" stroke="#ffffff" stroke-width="1"/>
''',
  'deciwerkout': '''
<circle cx="50" cy="50" r="47" fill="#3C5FB0"/>
<g transform="">
<rect x="9.5" y="38" width="7" height="20" rx="3.5" fill="#FFC83D" stroke="#111111" stroke-width="1.5"/>
<rect x="17.5" y="30" width="7" height="28" rx="3.5" fill="#FFC83D" stroke="#111111" stroke-width="1.5"/>
<rect x="25.5" y="28" width="7" height="30" rx="3.5" fill="#FFC83D" stroke="#111111" stroke-width="1.5"/>
<rect x="33.5" y="34" width="7" height="24" rx="3.5" fill="#FFC83D" stroke="#111111" stroke-width="1.5"/>
<rect x="9.5" y="52" width="31" height="26" rx="8" fill="#FFC83D" stroke="#111111" stroke-width="1.5"/>
<rect x="11" y="51" width="28" height="10" rx="0" fill="#FFC83D"/>
<g transform="rotate(38 42 62)">
<rect x="38" y="50" width="8" height="18" rx="4" fill="#FFC83D" stroke="#111111" stroke-width="1.5"/>
</g>
<rect x="13" y="76" width="24" height="20" rx="0" fill="#C8281E"/>
</g>
<g transform="translate(100 0) scale(-1 1)">
<rect x="9.5" y="38" width="7" height="20" rx="3.5" fill="#FFC83D" stroke="#111111" stroke-width="1.5"/>
<rect x="17.5" y="30" width="7" height="28" rx="3.5" fill="#FFC83D" stroke="#111111" stroke-width="1.5"/>
<rect x="25.5" y="28" width="7" height="30" rx="3.5" fill="#FFC83D" stroke="#111111" stroke-width="1.5"/>
<rect x="33.5" y="34" width="7" height="24" rx="3.5" fill="#FFC83D" stroke="#111111" stroke-width="1.5"/>
<rect x="9.5" y="52" width="31" height="26" rx="8" fill="#FFC83D" stroke="#111111" stroke-width="1.5"/>
<rect x="11" y="51" width="28" height="10" rx="0" fill="#FFC83D"/>
<g transform="rotate(38 42 62)">
<rect x="38" y="50" width="8" height="18" rx="4" fill="#FFC83D" stroke="#111111" stroke-width="1.5"/>
</g>
<rect x="13" y="76" width="24" height="20" rx="0" fill="#C8281E"/>
</g>

''',
  'toe_workout': '''
<circle cx="50" cy="50" r="47" fill="#3C5FB0"/>
<g transform="">
<g transform="translate(8 9) scale(0.42)">
<g transform="translate(100 0) scale(-1 1)">
<path d="M30 92L30.5 78Q22 72 17 62L9.5 51Q6 45 11 42Q16 39.5 20 45L30 57L29.5 31Q29.5 25 35 25Q40.5 25 40.5 31L41.5 48L41.5 23Q41.5 17 47 17Q52.5 17 52.5 23L53 48L53.5 27Q53.5 21 59 21Q64.5 21 64.5 27L64.5 51L65.5 37Q66 31 71 31Q76.5 31.5 76 38L74 66Q73 76 68 81L68 92Z" fill="#FFC83D" stroke="#111111" stroke-width="2.2"/>
</g>
</g>
<g transform="translate(9 47) scale(0.42)">
<g transform="translate(100 0) scale(-1 1)">
<path d="M36 96V74Q30 60 30 46Q30 38 39 38H62Q70 40 69 52Q66 66 66 76V96Z" fill="#FFC83D" stroke="#111111" stroke-width="2.2"/>
<rect x="30" y="19" width="14" height="21" rx="7" fill="#FFC83D" stroke="#111111" stroke-width="2.2"/>
<rect x="44.4" y="25" width="9.2" height="15" rx="4.6" fill="#FFC83D" stroke="#111111" stroke-width="2"/>
<rect x="52.8" y="28" width="8.4" height="15" rx="4.2" fill="#FFC83D" stroke="#111111" stroke-width="2"/>
<rect x="60.2" y="32" width="7.6" height="15" rx="3.8" fill="#FFC83D" stroke="#111111" stroke-width="2"/>
<rect x="66.6" y="37" width="6.8" height="15" rx="3.4" fill="#FFC83D" stroke="#111111" stroke-width="2"/>
<path d="M32 40Q50 36 67 44L64 54Q48 46 33 52Z" fill="#FFC83D"/>
</g>
</g>
</g>
<g transform="translate(100 0) scale(-1 1)">
<g transform="translate(8 9) scale(0.42)">
<g transform="translate(100 0) scale(-1 1)">
<path d="M30 92L30.5 78Q22 72 17 62L9.5 51Q6 45 11 42Q16 39.5 20 45L30 57L29.5 31Q29.5 25 35 25Q40.5 25 40.5 31L41.5 48L41.5 23Q41.5 17 47 17Q52.5 17 52.5 23L53 48L53.5 27Q53.5 21 59 21Q64.5 21 64.5 27L64.5 51L65.5 37Q66 31 71 31Q76.5 31.5 76 38L74 66Q73 76 68 81L68 92Z" fill="#FFC83D" stroke="#111111" stroke-width="2.2"/>
</g>
</g>
<g transform="translate(9 47) scale(0.42)">
<g transform="translate(100 0) scale(-1 1)">
<path d="M36 96V74Q30 60 30 46Q30 38 39 38H62Q70 40 69 52Q66 66 66 76V96Z" fill="#FFC83D" stroke="#111111" stroke-width="2.2"/>
<rect x="30" y="19" width="14" height="21" rx="7" fill="#FFC83D" stroke="#111111" stroke-width="2.2"/>
<rect x="44.4" y="25" width="9.2" height="15" rx="4.6" fill="#FFC83D" stroke="#111111" stroke-width="2"/>
<rect x="52.8" y="28" width="8.4" height="15" rx="4.2" fill="#FFC83D" stroke="#111111" stroke-width="2"/>
<rect x="60.2" y="32" width="7.6" height="15" rx="3.8" fill="#FFC83D" stroke="#111111" stroke-width="2"/>
<rect x="66.6" y="37" width="6.8" height="15" rx="3.4" fill="#FFC83D" stroke="#111111" stroke-width="2"/>
<path d="M32 40Q50 36 67 44L64 54Q48 46 33 52Z" fill="#FFC83D"/>
</g>
</g>
</g>
''',
  'body_temperature': '''
<circle cx="50" cy="50" r="47" fill="#9ED3F0"/>
<g transform="translate(46 50) scale(3.6)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.2"/>
</g>
<g transform="rotate(-24 54 66)">
<rect x="52" y="63" width="38" height="6" rx="3" fill="#ffffff" stroke="#111111" stroke-width="1.5"/>
<rect x="54" y="65" width="24" height="2" rx="1" fill="#C8281E"/>
</g>
<rect x="56" y="16" width="34" height="17" rx="4" fill="#ffffff" stroke="#111111" stroke-width="1.5"/>
<text x="73" y="29" font-size="12" fill="#C8281E" text-anchor="middle">100°</text>
<circle cx="28" cy="62" r="4" fill="#D94F8C"/>
<path d="M22 34Q18 40 22 44" stroke="#3C5FB0" stroke-width="2.5"/>
''',
  'nice': '''
<circle cx="50" cy="50" r="47" fill="#D94F8C"/>
<path d="M50 3A47 47 0 0 0 50 97A23.5 23.5 0 0 0 50 50A23.5 23.5 0 0 1 50 3Z" fill="#9B5DE5"/>
<circle cx="50" cy="26.5" r="6.5" fill="#9B5DE5"/>
<circle cx="50" cy="73.5" r="6.5" fill="#D94F8C"/>
<circle cx="50" cy="50" r="45.5" stroke="#6B1F6E" stroke-width="3"/>
''',
  'lifer': '''
<circle cx="50" cy="50" r="47" fill="#CDEBF7"/>
<path d="M42 82V92M58 82V92M37 92H47M53 92H63" stroke="#FF6A1F" stroke-width="3"/>
<ellipse cx="50" cy="60" rx="30" ry="26" fill="#7F8FA6"/>
<path d="M26 50Q14 40 14 60Q18 72 30 70ZM74 50Q86 40 86 60Q82 72 70 70Z" fill="#5F6E85" stroke="#111111" stroke-width="1.5"/>
<path d="M36 50Q38 34 50 34Q62 34 64 50Q50 60 36 50Z" fill="#2FB08C"/>
<circle cx="50" cy="24" r="12" fill="#7F8FA6"/>
<rect x="38" y="15" width="24" height="4" rx="2" fill="#C8281E"/>
<circle cx="45" cy="23" r="2.8" fill="#FF6A1F"/>
<circle cx="55" cy="23" r="2.8" fill="#FF6A1F"/>
<circle cx="45" cy="23" r="1.2" fill="#111111"/>
<circle cx="55" cy="23" r="1.2" fill="#111111"/>
<path d="M47 27H53L50 33Z" fill="#FFC83D"/>
<path d="M40 60Q45 66 50 60Q55 66 60 60M50 60V76" stroke="#111111" stroke-width="2"/>
''',
  'ready_player_2': '''
<circle cx="50" cy="50" r="47" fill="#111111"/>
<rect x="23" y="36" width="10.7" height="4.2" rx="0" fill="#FFC83D"/>
<rect x="19.5" y="40" width="17.7" height="4.2" rx="0" fill="#C8281E"/>
<rect x="23" y="44" width="10.7" height="8.2" rx="0" fill="#FFC83D"/>
<rect x="19.5" y="52" width="17.7" height="12.2" rx="0" fill="#C8281E"/>
<rect x="16" y="44" width="3.7" height="12.2" rx="0" fill="#FFC83D"/>
<rect x="37" y="44" width="3.7" height="12.2" rx="0" fill="#FFC83D"/>
<rect x="23" y="64" width="3.7" height="8.2" rx="0" fill="#ffffff"/>
<rect x="30" y="64" width="3.7" height="8.2" rx="0" fill="#ffffff"/>
<rect x="10" y="38" width="37" height="3" rx="0" fill="#BDBDBD"/>
<rect x="10" y="32" width="4" height="15" rx="0" fill="#C8281E"/>
<rect x="43" y="32" width="4" height="15" rx="0" fill="#C8281E"/>
<rect x="63" y="36" width="10.7" height="4.2" rx="0" fill="#FFC83D"/>
<rect x="59.5" y="40" width="17.7" height="4.2" rx="0" fill="#3C5FB0"/>
<rect x="63" y="44" width="10.7" height="8.2" rx="0" fill="#FFC83D"/>
<rect x="59.5" y="52" width="17.7" height="12.2" rx="0" fill="#3C5FB0"/>
<rect x="56" y="44" width="3.7" height="12.2" rx="0" fill="#FFC83D"/>
<rect x="77" y="44" width="3.7" height="12.2" rx="0" fill="#FFC83D"/>
<rect x="63" y="64" width="3.7" height="8.2" rx="0" fill="#ffffff"/>
<rect x="70" y="64" width="3.7" height="8.2" rx="0" fill="#ffffff"/>
<rect x="50" y="38" width="37" height="3" rx="0" fill="#BDBDBD"/>
<rect x="50" y="32" width="4" height="15" rx="0" fill="#3C5FB0"/>
<rect x="83" y="32" width="4" height="15" rx="0" fill="#3C5FB0"/>
<text x="50" y="24" font-size="11" fill="#FFC83D" text-anchor="middle">READY</text>
<text x="50" y="85" font-size="11" fill="#ffffff" text-anchor="middle">1P  2P</text>
''',
  'squad_goals': '''
<circle cx="50" cy="50" r="47" fill="#2FB08C"/>
<g transform="translate(22 62) scale(1.05)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<ellipse cx="0" cy="4.4" rx="1.7" ry="2" fill="#111111"/>
</g>
<rect x="14" y="71" width="16" height="30" rx="5" fill="#C8281E"/>
<g transform="translate(36 74) scale(1.05)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#3C5FB0"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<ellipse cx="0" cy="4.4" rx="1.7" ry="2" fill="#111111"/>
</g>
<rect x="28" y="83" width="16" height="30" rx="5" fill="#3C5FB0"/>
<g transform="translate(50 64) scale(1.05)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#3D8B4A"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<ellipse cx="0" cy="4.4" rx="1.7" ry="2" fill="#111111"/>
</g>
<rect x="42" y="73" width="16" height="30" rx="5" fill="#3D8B4A"/>
<g transform="translate(64 74) scale(1.05)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#6B3FA0"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<ellipse cx="0" cy="4.4" rx="1.7" ry="2" fill="#111111"/>
</g>
<rect x="56" y="83" width="16" height="30" rx="5" fill="#6B3FA0"/>
<g transform="translate(78 62) scale(1.05)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#FF6A1F"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<ellipse cx="0" cy="4.4" rx="1.7" ry="2" fill="#111111"/>
</g>
<rect x="70" y="71" width="16" height="30" rx="5" fill="#FF6A1F"/>
<rect x="8" y="30" width="26" height="14" rx="5.38" fill="#ffffff"/>
<path d="M14.5 43l-2 6l8 -6z" fill="#ffffff"/>
<circle cx="17" cy="37" r="1.3" fill="#111111"/>
<circle cx="21" cy="37" r="1.3" fill="#111111"/>
<circle cx="25" cy="37" r="1.3" fill="#111111"/>
<rect x="36" y="14" width="28" height="15" rx="5.77" fill="#ffffff"/>
<path d="M57 28l2 6l-8 -6z" fill="#ffffff"/>
<circle cx="46" cy="21.5" r="1.3" fill="#111111"/>
<circle cx="50" cy="21.5" r="1.3" fill="#111111"/>
<circle cx="54" cy="21.5" r="1.3" fill="#111111"/>
<rect x="66" y="30" width="26" height="14" rx="5.38" fill="#ffffff"/>
<path d="M85.5 43l2 6l-8 -6z" fill="#ffffff"/>
<circle cx="75" cy="37" r="1.3" fill="#111111"/>
<circle cx="79" cy="37" r="1.3" fill="#111111"/>
<circle cx="83" cy="37" r="1.3" fill="#111111"/>
<rect x="36" y="38" width="26" height="12" rx="4.62" fill="#FFC83D"/>
<path d="M42.5 49l-2 6l8 -6z" fill="#FFC83D"/>
<circle cx="45" cy="44" r="1.3" fill="#111111"/>
<circle cx="49" cy="44" r="1.3" fill="#111111"/>
<circle cx="53" cy="44" r="1.3" fill="#111111"/>
''',
  'influencer': '''
<circle cx="50" cy="50" r="47" fill="#111111"/>
<rect x="26" y="9" width="48" height="82" rx="6" fill="#23E0E0"/>
<rect x="30" y="9" width="48" height="82" rx="6" fill="#FF2BD6"/>
<rect x="28" y="9" width="46" height="82" rx="6" fill="#111111"/>
<rect x="31" y="13" width="40" height="73" rx="2" fill="#9ED3F0"/>
<g transform="translate(36 26) scale(0.8)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<ellipse cx="0" cy="4.4" rx="1.7" ry="2" fill="#111111"/>
</g>
<g transform="translate(50 24) scale(0.8)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#3C5FB0"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<g transform="translate(64 27) scale(0.8)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#3D8B4A"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.2"/>
</g>
<g transform="translate(37 42) scale(0.8)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#6B3FA0"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.2"/>
</g>
<g transform="translate(51 41) scale(0.8)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#FF6A1F"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<ellipse cx="0" cy="4.4" rx="1.7" ry="2" fill="#111111"/>
</g>
<g transform="translate(64 43) scale(0.8)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<g transform="translate(36 59) scale(0.8)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#3C5FB0"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<g transform="translate(50 58) scale(0.8)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#3D8B4A"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.2"/>
</g>
<g transform="translate(63 60) scale(0.8)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#6B3FA0"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<ellipse cx="0" cy="4.4" rx="1.7" ry="2" fill="#111111"/>
</g>
<g transform="translate(50 74) scale(0.8)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#FF6A1F"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.2"/>
</g>
<rect x="14" y="33" width="72" height="7" rx="0" fill="#FF2BD6"/>
<rect x="19" y="33" width="63" height="7" rx="0" fill="#9ED3F0"/>
<rect x="18" y="33" width="12" height="7" rx="0" fill="#E8A23A"/>
<circle cx="22" cy="36.5" r="1" fill="#111111"/>
<circle cx="27" cy="36.5" r="1" fill="#111111"/>
<rect x="35" y="33" width="12" height="7" rx="0" fill="#FFC83D"/>
<circle cx="39" cy="36.5" r="1" fill="#111111"/>
<circle cx="44" cy="36.5" r="1" fill="#111111"/>
<rect x="51" y="33" width="12" height="7" rx="0" fill="#FFC83D"/>
<circle cx="55" cy="36.5" r="1" fill="#111111"/>
<circle cx="60" cy="36.5" r="1" fill="#111111"/>
<rect x="68" y="33" width="12" height="7" rx="0" fill="#FFC83D"/>
<circle cx="72" cy="36.5" r="1" fill="#111111"/>
<circle cx="77" cy="36.5" r="1" fill="#111111"/>
<rect x="8" y="50" width="60" height="5" rx="0" fill="#23E0E0"/>
<rect x="13" y="50" width="52" height="5" rx="0" fill="#111111"/>
<rect x="18" y="50" width="6" height="5" rx="0" fill="#ffffff"/>
<rect x="26" y="50" width="3" height="5" rx="0" fill="#C8281E"/>
<rect x="31" y="50" width="6" height="5" rx="0" fill="#3D8B4A"/>
<rect x="43" y="50" width="3" height="5" rx="0" fill="#D94F8C"/>
<rect x="55" y="50" width="6" height="5" rx="0" fill="#FFC83D"/>
<rect x="33" y="66" width="60" height="8" rx="0" fill="#23E0E0"/>
<rect x="33" y="66" width="55" height="8" rx="0" fill="#FFC83D"/>
<circle cx="40" cy="70" r="1.5" fill="#111111"/>
<circle cx="46" cy="70" r="1.5" fill="#111111"/>
<circle cx="56" cy="70" r="1.5" fill="#111111"/>
<circle cx="62" cy="70" r="1.5" fill="#111111"/>
<circle cx="72" cy="70" r="1.5" fill="#111111"/>
<circle cx="78" cy="70" r="1.5" fill="#111111"/>
<rect x="22" y="80" width="20" height="4" rx="0" fill="#FF2BD6"/>
<rect x="60" y="17" width="26" height="3" rx="0" fill="#ffffff"/>
<rect x="16" y="21" width="14" height="3" rx="0" fill="#23E0E0"/>
''',
  'dat_ass': '''
<circle cx="50" cy="50" r="47" fill="#3D8B4A"/>
<path d="M34 36Q22 8 30 6Q40 8 44 32ZM66 36Q78 8 70 6Q60 8 56 32Z" fill="#8C8C86"/>
<path d="M35 30Q30 14 32 12Q38 16 40 30ZM65 30Q70 14 68 12Q62 16 60 30Z" fill="#D94F8C"/>
<path d="M30 40Q32 28 50 28Q68 28 70 40L66 72Q62 88 50 88Q38 88 34 72Z" fill="#8C8C86"/>
<ellipse cx="50" cy="76" rx="16" ry="13" fill="#F4EAD0"/>
<rect x="30" y="34" width="40" height="6" rx="2" fill="#C8281E"/>
<circle cx="40" cy="48" r="3" fill="#111111"/>
<circle cx="60" cy="48" r="3" fill="#111111"/>
<circle cx="44" cy="74" r="1.8" fill="#111111"/>
<circle cx="56" cy="74" r="1.8" fill="#111111"/>
<path d="M41 81Q50 88 59 81" stroke="#111111" stroke-width="2"/>
<path d="M36 43L44 44M64 43L56 44" stroke="#111111" stroke-width="2.2"/>
''',
  'curls_for_da_boys': '''
<circle cx="50" cy="50" r="47" fill="#24407F"/>
<path d="M50 66V100" stroke="#C8281E" stroke-width="30"/>
<path d="M39 72L24 86L33 62" stroke="#FFC83D" stroke-width="8"/>
<path d="M61 72L76 86L67 62" stroke="#FFC83D" stroke-width="8"/>
<g transform="translate(33 58) rotate(0) scale(0.95)">
<rect x="-8" y="-1.6" width="16" height="3.2" rx="1" fill="#BDBDBD"/>
<rect x="-13" y="-6" width="6" height="12" rx="2" fill="#BDBDBD"/>
<rect x="7" y="-6" width="6" height="12" rx="2" fill="#BDBDBD"/>
</g>
<g transform="translate(67 58) rotate(0) scale(0.95)">
<rect x="-8" y="-1.6" width="16" height="3.2" rx="1" fill="#BDBDBD"/>
<rect x="-13" y="-6" width="6" height="12" rx="2" fill="#BDBDBD"/>
<rect x="7" y="-6" width="6" height="12" rx="2" fill="#BDBDBD"/>
</g>
<circle cx="30" cy="36" r="8" fill="#5B3416"/>
<path d="M26.4 36.8A3.6 3.6 0 1 1 30.8 40" stroke="#A8692F" stroke-width="1.3"/>
<circle cx="70" cy="36" r="8" fill="#5B3416"/>
<path d="M66.4 36.8A3.6 3.6 0 1 1 70.8 40" stroke="#A8692F" stroke-width="1.3"/>
<circle cx="31" cy="24" r="9" fill="#5B3416"/>
<path d="M26.95 24.9A4.05 4.05 0 1 1 31.9 28.5" stroke="#A8692F" stroke-width="1.3"/>
<circle cx="69" cy="24" r="9" fill="#5B3416"/>
<path d="M64.95 24.9A4.05 4.05 0 1 1 69.9 28.5" stroke="#A8692F" stroke-width="1.3"/>
<circle cx="41" cy="15" r="9" fill="#5B3416"/>
<path d="M36.95 15.9A4.05 4.05 0 1 1 41.9 19.5" stroke="#A8692F" stroke-width="1.3"/>
<circle cx="59" cy="15" r="9" fill="#5B3416"/>
<path d="M54.95 15.9A4.05 4.05 0 1 1 59.9 19.5" stroke="#A8692F" stroke-width="1.3"/>
<circle cx="50" cy="12" r="9" fill="#5B3416"/>
<path d="M45.95 12.9A4.05 4.05 0 1 1 50.9 16.5" stroke="#A8692F" stroke-width="1.3"/>
<ellipse cx="50" cy="36" rx="17" ry="18" fill="#FFC83D"/>
<circle cx="38" cy="24" r="6.5" fill="#5B3416"/>
<path d="M35.08 24.65A2.93 2.93 0 1 1 38.65 27.25" stroke="#A8692F" stroke-width="1.3"/>
<circle cx="46" cy="22" r="6.5" fill="#5B3416"/>
<path d="M43.08 22.65A2.93 2.93 0 1 1 46.65 25.25" stroke="#A8692F" stroke-width="1.3"/>
<circle cx="54" cy="22" r="6.5" fill="#5B3416"/>
<path d="M51.08 22.65A2.93 2.93 0 1 1 54.65 25.25" stroke="#A8692F" stroke-width="1.3"/>
<circle cx="62" cy="24" r="6.5" fill="#5B3416"/>
<path d="M59.08 24.65A2.93 2.93 0 1 1 62.65 27.25" stroke="#A8692F" stroke-width="1.3"/>
<circle cx="33" cy="30" r="5" fill="#5B3416"/>
<path d="M30.75 30.5A2.25 2.25 0 1 1 33.5 32.5" stroke="#A8692F" stroke-width="1.3"/>
<circle cx="67" cy="30" r="5" fill="#5B3416"/>
<path d="M64.75 30.5A2.25 2.25 0 1 1 67.5 32.5" stroke="#A8692F" stroke-width="1.3"/>
<path d="M40 33.5L46 32.5M60 33.5L54 32.5" stroke="#111111" stroke-width="2"/>
<circle cx="43.5" cy="38" r="1.9" fill="#111111"/>
<circle cx="56.5" cy="38" r="1.9" fill="#111111"/>
<path d="M43 45Q51 51 58 44" stroke="#111111" stroke-width="2.2"/>
''',
  'first': '''
<circle cx="50" cy="50" r="47" fill="#FFC83D"/>
<rect x="10" y="20" width="80" height="42" rx="16.15" fill="#ffffff"/>
<path d="M30 61l-2 6l8 -6z" fill="#ffffff"/>
<text x="50" y="48" font-size="24" fill="#111111" text-anchor="middle">first</text>
<circle cx="30" cy="80" r="9" fill="#FF6A1F"/>
<g transform="translate(30 80) scale(1.1)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<rect x="-6" y="-1.6" width="5.4" height="3.4" rx="1" fill="#111111"/>
<rect x="0.6" y="-1.6" width="5.4" height="3.4" rx="1" fill="#111111"/>
<path d="M-2 -1H2" stroke="#111111" stroke-width="1"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<path d="M50 78H80" stroke="#111111" stroke-width="3"/>
<path d="M50 86H68" stroke="#BDBDBD" stroke-width="3"/>
<circle cx="84" cy="22" r="9" fill="#C8281E"/>
<text x="84" y="26" font-size="11" fill="#ffffff" text-anchor="middle">1</text>
''',
  'bench_1_you': '''
<circle cx="50" cy="50" r="47" fill="#9ED3F0"/>
<rect x="0" y="84" width="100" height="20" rx="0" fill="#8C8C86"/>
<rect x="18" y="66" width="58" height="6" rx="2" fill="#111111"/>
<path d="M26 72V86M68 72V86" stroke="#111111" stroke-width="4"/>
<path d="M36 60H70L78 74V84" stroke="#24407F" stroke-width="7"/>
<path d="M34 60H54" stroke="#C8281E" stroke-width="11"/>
<g transform="translate(24 58) scale(1.05)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.2"/>
</g>
<path d="M42 58V38" stroke="#FFC83D" stroke-width="5"/>
<rect x="12" y="34.6" width="64" height="2.8" rx="1" fill="#BDBDBD"/>
<rect x="15" y="26" width="5" height="20" rx="2" fill="#111111"/>
<rect x="68" y="26" width="5" height="20" rx="2" fill="#111111"/>
<path d="M44 32H56L58 40" stroke="#24407F" stroke-width="5"/>
<path d="M44 20V32" stroke="#C8281E" stroke-width="9"/>
<g transform="translate(44 14) scale(0.95)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<path d="M44 22L56 26" stroke="#FFC83D" stroke-width="4"/>
''',
  'squat_2_you': '''
<circle cx="50" cy="50" r="47" fill="#FF6A1F"/>
<path d="M50 60L36 66L38 86M50 60L64 66L62 86" stroke="#24407F" stroke-width="7"/>
<path d="M50 46V60" stroke="#C8281E" stroke-width="13"/>
<path d="M50 48L34 40M50 48L66 40" stroke="#FFC83D" stroke-width="5"/>
<rect x="6" y="37" width="88" height="3" rx="1" fill="#BDBDBD"/>
<g transform="translate(50 30) scale(1.2)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.2"/>
</g>
<path d="M14 48V60L10 70M14 60L18 70" stroke="#24407F" stroke-width="4"/>
<path d="M14 46V56" stroke="#3C5FB0" stroke-width="8"/>
<path d="M14 46L9 38M14 46L19 38" stroke="#FFC83D" stroke-width="3"/>
<g transform="translate(14 32) scale(0.8)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#3C5FB0"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<path d="M86 48V60L82 70M86 60L90 70" stroke="#24407F" stroke-width="4"/>
<path d="M86 46V56" stroke="#3C5FB0" stroke-width="8"/>
<path d="M86 46L81 38M86 46L91 38" stroke="#FFC83D" stroke-width="3"/>
<g transform="translate(86 32) scale(0.8)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#3C5FB0"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
''',
  'squat_1_you': '''
<circle cx="50" cy="50" r="47" fill="#2FB08C"/>
<rect x="0" y="84" width="100" height="20" rx="0" fill="#24407F"/>
<path d="M30 42V66H48M30 66V84M48 66V84" stroke="#8A5426" stroke-width="4"/>
<path d="M38 62H56V82" stroke="#24407F" stroke-width="7"/>
<path d="M38 46V60" stroke="#C8281E" stroke-width="11"/>
<g transform="translate(38 36) scale(1.05)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.2"/>
</g>
<path d="M50 56H68V74" stroke="#111111" stroke-width="6"/>
<path d="M50 40V54" stroke="#3C5FB0" stroke-width="10"/>
<g transform="translate(50 29) scale(1.05)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#3C5FB0"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<path d="M50 44L64 50" stroke="#FFC83D" stroke-width="4"/>
''',
  'deadlift_3_you': '''
<circle cx="50" cy="50" r="47" fill="#24407F"/>
<circle cx="34" cy="20" r="11" fill="#C8281E"/>
<circle cx="50" cy="14" r="11" fill="#FFC83D"/>
<circle cx="66" cy="20" r="11" fill="#3D8B4A"/>
<path d="M34 31L49 46M50 25V46M66 31L51 46" stroke="#ffffff" stroke-width="1.2"/>
<g transform="translate(50 48) scale(1.05)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<rect x="-6" y="-1.6" width="5.4" height="3.4" rx="1" fill="#111111"/>
<rect x="0.6" y="-1.6" width="5.4" height="3.4" rx="1" fill="#111111"/>
<path d="M-2 -1H2" stroke="#111111" stroke-width="1"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<path d="M50 58V68L45 78M50 68L55 78" stroke="#FFC83D" stroke-width="4"/>
<path d="M50 56V66" stroke="#D94F8C" stroke-width="10"/>
<path d="M46 58L36 80M54 58L64 80" stroke="#FFC83D" stroke-width="4"/>
<rect x="8" y="80.6" width="84" height="2.8" rx="1" fill="#BDBDBD"/>
<rect x="11" y="70" width="8" height="24" rx="2" fill="#BDBDBD"/>
<rect x="81" y="70" width="8" height="24" rx="2" fill="#BDBDBD"/>
''',
  'good_achievement': '''
<circle cx="50" cy="50" r="47" fill="#3C5FB0"/>
<path d="M50 10L59.4 35.1L86.1 36.3L65.2 52.9L72.3 78.7L50 64L27.7 78.7L34.8 52.9L13.9 36.3L40.6 35.1Z" fill="#FFC83D"/>
<circle cx="42" cy="44" r="2.5" fill="#111111"/>
<circle cx="58" cy="44" r="2.5" fill="#111111"/>
<path d="M42 53Q50 61 58 53" stroke="#111111" stroke-width="2.5"/>
<circle cx="36" cy="51" r="3" fill="#FF6A1F"/>
<circle cx="64" cy="51" r="3" fill="#FF6A1F"/>
<rect x="6" y="75" width="88" height="4" rx="2" fill="#BDBDBD"/>
<rect x="12" y="72" width="3" height="10" rx="1" fill="#ffffff"/>
<rect x="85" y="72" width="3" height="10" rx="1" fill="#ffffff"/>
''',
  'many_releases': '''
<circle cx="50" cy="50" r="47" fill="#3C5FB0"/>
<path d="M22 10V21M17 16L22 22L27 16" stroke="#ffffff" stroke-width="3"/>
<path d="M50 4V15M45 10L50 16L55 10" stroke="#ffffff" stroke-width="3"/>
<path d="M78 10V21M73 16L78 22L83 16" stroke="#ffffff" stroke-width="3"/>
<path d="M14 34V45M9 40L14 46L19 40" stroke="#ffffff" stroke-width="3"/>
<path d="M86 34V45M81 40L86 46L91 40" stroke="#ffffff" stroke-width="3"/>
<rect x="33" y="28" width="34" height="62" rx="6" fill="#111111"/>
<rect x="36" y="32" width="28" height="53" rx="2" fill="#FFC83D"/>
<g transform="translate(50 56) scale(2.1)">
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-4.5 -2.5L-1.5 -1.5M4.5 -2.5L1.5 -1.5M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.1"/>
</g>
<circle cx="64" cy="48" r="2.6" fill="#9ED3F0"/>
<path d="M64 43L61.8 47.5H66.2Z" fill="#9ED3F0"/>
<rect x="38" y="73" width="24" height="5" rx="2.5" fill="#ffffff" stroke="#111111" stroke-width="1.2"/>
<rect x="39" y="74" width="17" height="3" rx="1.5" fill="#3D8B4A"/>
''',
  'vibe_peruser': '''
<circle cx="50" cy="50" r="47" fill="#CDEBF7"/>
<rect x="0" y="78" width="100" height="30" rx="0" fill="#8A5426"/>
<rect x="29" y="20" width="42" height="34" rx="8" fill="#FF6A1F" stroke="#111111" stroke-width="2"/>
<path d="M50 20V12" stroke="#111111" stroke-width="2.5"/>
<circle cx="50" cy="10" r="3.5" fill="#C8281E"/>
<rect x="35" y="28" width="30" height="14" rx="5" fill="#111111"/>
<circle cx="43" cy="35" r="2.8" fill="#ffffff"/>
<circle cx="57" cy="35" r="2.8" fill="#ffffff"/>
<path d="M44 48H56" stroke="#111111" stroke-width="2"/>
<path d="M75 24Q80 32 75 34Q70 32 75 24Z" fill="#3C5FB0"/>
<path d="M22 30Q27 38 22 40Q17 38 22 30Z" fill="#3C5FB0"/>
<rect x="33" y="54" width="34" height="14" rx="3" fill="#FF6A1F" stroke="#111111" stroke-width="2"/>
<path d="M31 60L24 74H36M69 60L76 74H64" stroke="#FF6A1F" stroke-width="6"/>
<path d="M36 62H64V74H36Z" fill="#ffffff" stroke="#111111" stroke-width="1.5"/>
<path d="M41 66H59M41 70H54" stroke="#BDBDBD" stroke-width="1.8"/>
<rect x="26" y="72" width="48" height="14" rx="3" fill="#111111"/>
<rect x="30.5" y="75" width="5" height="3" rx="1" fill="#BDBDBD"/>
<rect x="32" y="80" width="5" height="3" rx="1" fill="#BDBDBD"/>
<rect x="38.5" y="75" width="5" height="3" rx="1" fill="#BDBDBD"/>
<rect x="40" y="80" width="5" height="3" rx="1" fill="#BDBDBD"/>
<rect x="46.5" y="75" width="5" height="3" rx="1" fill="#BDBDBD"/>
<rect x="48" y="80" width="5" height="3" rx="1" fill="#BDBDBD"/>
<rect x="54.5" y="75" width="5" height="3" rx="1" fill="#BDBDBD"/>
<rect x="56" y="80" width="5" height="3" rx="1" fill="#BDBDBD"/>
<rect x="62.5" y="75" width="5" height="3" rx="1" fill="#BDBDBD"/>
<rect x="64" y="80" width="5" height="3" rx="1" fill="#BDBDBD"/>
''',
  'picky': '''
<circle cx="50" cy="50" r="47" fill="#D94F8C"/>
<path d="M18 6V24" stroke="#ffffff" stroke-width="1.8"/>
<circle cx="18" cy="34" r="11.5" fill="#FFC83D" stroke="#111111" stroke-width="1.8"/>
<g transform="translate(18 33) scale(1.25)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
<path d="M50 6V12" stroke="#ffffff" stroke-width="1.8"/>
<circle cx="50" cy="22" r="11.5" fill="#3D8B4A" stroke="#111111" stroke-width="1.8"/>
<g transform="translate(50 21) scale(1.25)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.3"/>
</g>
<path d="M82 6V24" stroke="#ffffff" stroke-width="1.8"/>
<circle cx="82" cy="34" r="11.5" fill="#9ED3F0" stroke="#111111" stroke-width="1.8"/>
<g transform="translate(82 33) scale(1.25)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.3"/>
</g>
<path d="M4 6H96" stroke="#ffffff" stroke-width="3"/>
<g transform="translate(50 72) scale(2.3)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.2"/>
</g>
<path d="M38 65L45 67.5M62 65L55 67.5" stroke="#111111" stroke-width="2"/>
<path d="M74 100L73 84L62 86" stroke="#FFC83D" stroke-width="6"/>
''',
  'motivational_tweaker': '''
<circle cx="50" cy="50" r="47" fill="#9ED3F0"/>
<path d="M14 100Q14 70 42 68Q70 70 72 100Z" fill="#ffffff" stroke="#111111" stroke-width="2.2"/>
<path d="M30 72Q48 82 52 100M24 78Q38 86 42 100" stroke="#BDBDBD" stroke-width="2"/>
<g transform="translate(42 42) scale(1)">
<circle cx="0" cy="0" r="21" fill="#FFC83D" stroke="#111111" stroke-width="2"/>
<circle cx="-8" cy="-3" r="6.5" fill="#ffffff" stroke="#111111" stroke-width="1.6"/>
<circle cx="-7" cy="-2" r="1.95" fill="#111111"/>
<circle cx="8" cy="-3" r="7.5" fill="#ffffff" stroke="#111111" stroke-width="1.6"/>
<circle cx="6" cy="-5" r="2.25" fill="#111111"/>
<ellipse cx="2" cy="12" rx="6" ry="5" fill="#111111"/>
<ellipse cx="2" cy="14.5" rx="3.5" ry="2" fill="#C8281E"/>
<path d="M-15 -13L-5 -12M4 -14L15 -10" stroke="#111111" stroke-width="2"/>
</g>
<g transform="translate(24 31) rotate(-70)">
<ellipse cx="0" cy="0" rx="6" ry="2.8" fill="#3D8B4A" stroke="#1F5A2B" stroke-width="1"/>
</g>
<g transform="translate(27 24) rotate(-50)">
<ellipse cx="0" cy="0" rx="6" ry="2.8" fill="#3D8B4A" stroke="#1F5A2B" stroke-width="1"/>
</g>
<g transform="translate(34 20) rotate(-25)">
<ellipse cx="0" cy="0" rx="6" ry="2.8" fill="#3D8B4A" stroke="#1F5A2B" stroke-width="1"/>
</g>
<g transform="translate(60 31) rotate(70)">
<ellipse cx="0" cy="0" rx="6" ry="2.8" fill="#3D8B4A" stroke="#1F5A2B" stroke-width="1"/>
</g>
<g transform="translate(57 24) rotate(50)">
<ellipse cx="0" cy="0" rx="6" ry="2.8" fill="#3D8B4A" stroke="#1F5A2B" stroke-width="1"/>
</g>
<g transform="translate(50 20) rotate(25)">
<ellipse cx="0" cy="0" rx="6" ry="2.8" fill="#3D8B4A" stroke="#1F5A2B" stroke-width="1"/>
</g>
<g transform="translate(64 57) rotate(-14) scale(0.95)">
<path d="M0 -4L24 -14V14L0 4Z" fill="#C8281E" stroke="#111111" stroke-width="2"/>
<rect x="-7" y="-5" width="8" height="10" rx="2" fill="#ffffff" stroke="#111111" stroke-width="2"/>
<ellipse cx="24" cy="0" rx="4" ry="14" fill="#8E1912" stroke="#111111" stroke-width="2"/>
<path d="M4 5L6 14H11L10 7" stroke="#111111" stroke-width="2.4"/>
</g>
<path d="M60 86L70 68" stroke="#FFC83D" stroke-width="7"/>
<path d="M91 34L96 29M94 47H99" stroke="#111111" stroke-width="2.5"/>
''',
  'quiche': '''
<circle cx="50" cy="50" r="47" fill="#24407F"/>
<g transform="rotate(0 50 54)">
<circle cx="50" cy="18" r="8" fill="#D98E3A" stroke="#111111" stroke-width="2"/>
</g>
<g transform="rotate(30 50 54)">
<circle cx="50" cy="18" r="8" fill="#D98E3A" stroke="#111111" stroke-width="2"/>
</g>
<g transform="rotate(60 50 54)">
<circle cx="50" cy="18" r="8" fill="#D98E3A" stroke="#111111" stroke-width="2"/>
</g>
<g transform="rotate(90 50 54)">
<circle cx="50" cy="18" r="8" fill="#D98E3A" stroke="#111111" stroke-width="2"/>
</g>
<g transform="rotate(120 50 54)">
<circle cx="50" cy="18" r="8" fill="#D98E3A" stroke="#111111" stroke-width="2"/>
</g>
<g transform="rotate(150 50 54)">
<circle cx="50" cy="18" r="8" fill="#D98E3A" stroke="#111111" stroke-width="2"/>
</g>
<g transform="rotate(180 50 54)">
<circle cx="50" cy="18" r="8" fill="#D98E3A" stroke="#111111" stroke-width="2"/>
</g>
<g transform="rotate(210 50 54)">
<circle cx="50" cy="18" r="8" fill="#D98E3A" stroke="#111111" stroke-width="2"/>
</g>
<g transform="rotate(240 50 54)">
<circle cx="50" cy="18" r="8" fill="#D98E3A" stroke="#111111" stroke-width="2"/>
</g>
<g transform="rotate(270 50 54)">
<circle cx="50" cy="18" r="8" fill="#D98E3A" stroke="#111111" stroke-width="2"/>
</g>
<g transform="rotate(300 50 54)">
<circle cx="50" cy="18" r="8" fill="#D98E3A" stroke="#111111" stroke-width="2"/>
</g>
<g transform="rotate(330 50 54)">
<circle cx="50" cy="18" r="8" fill="#D98E3A" stroke="#111111" stroke-width="2"/>
</g>
<circle cx="50" cy="54" r="36" fill="#D98E3A"/>
<circle cx="50" cy="54" r="30" fill="#FFE08A" stroke="#111111" stroke-width="2"/>
<path d="M50 54V24A30 30 0 0 1 80 54Z" fill="#F4B942" stroke="#111111" stroke-width="2"/>
<rect x="46" y="3" width="8" height="8" rx="2" fill="#BDBDBD" stroke="#111111" stroke-width="2"/>
<circle cx="34" cy="40" r="2.8" fill="#3D8B4A"/>
<circle cx="32" cy="66" r="2.8" fill="#C8281E"/>
<circle cx="62" cy="74" r="2.8" fill="#3D8B4A"/>
<circle cx="48" cy="78" r="2.8" fill="#C8281E"/>
<g transform="translate(42 62) scale(1.5)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
<path d="M50 54V28M50 54H76" stroke="#111111" stroke-width="3"/>
<circle cx="50" cy="54" r="3" fill="#C8281E"/>
''',
  'gold_standard': '''
<circle cx="50" cy="50" r="47" fill="#6B3FA0"/>
<circle cx="50" cy="48" r="34" fill="#FFE08A"/>
<rect x="4" y="30" width="92" height="3.2" rx="1" fill="#BDBDBD"/>
<rect x="11" y="13" width="7" height="37" rx="2" fill="#F2B51D" stroke="#111111" stroke-width="2"/>
<rect x="20" y="13" width="7" height="37" rx="2" fill="#F2B51D" stroke="#111111" stroke-width="2"/>
<rect x="73" y="13" width="7" height="37" rx="2" fill="#F2B51D" stroke="#111111" stroke-width="2"/>
<rect x="82" y="13" width="7" height="37" rx="2" fill="#F2B51D" stroke="#111111" stroke-width="2"/>
<path d="M38 72L32 33M62 72L68 33" stroke="#FFC83D" stroke-width="7"/>
<path d="M50 66V100" stroke="#F2B51D" stroke-width="27"/>
<path d="M44 60L50 76L56 60" stroke="#C8281E" stroke-width="3"/>
<circle cx="50" cy="80" r="7.5" fill="#F2B51D" stroke="#111111" stroke-width="2"/>
<path d="M50 75.4L51.1 78.4L54.4 78.6L51.8 80.6L52.7 83.7L50 81.9L47.3 83.7L48.2 80.6L45.6 78.6L48.9 78.4Z" fill="#ffffff"/>
<g transform="translate(50 49) scale(1.9)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<rect x="-6" y="-1.6" width="5.4" height="3.4" rx="1" fill="#111111"/>
<rect x="0.6" y="-1.6" width="5.4" height="3.4" rx="1" fill="#111111"/>
<path d="M-2 -1H2" stroke="#111111" stroke-width="1"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
''',
  'magic_pudding': '''
<circle cx="50" cy="50" r="47" fill="#9ED3F0"/>
<rect x="0" y="80" width="100" height="30" rx="0" fill="#3D8B4A"/>
<ellipse cx="50" cy="76" rx="42" ry="7" fill="#ffffff" stroke="#111111" stroke-width="2.2"/>
<path d="M36 78L30 92M64 78L70 92" stroke="#111111" stroke-width="3.2"/>
<g transform="translate(28 93) scale(-1 1)">
<path d="M-4 -4H1L7 0Q9 3 7 4H-4Z" fill="#C8281E"/>
<rect x="-4" y="3" width="12" height="2" rx="1" fill="#ffffff"/>
</g>
<g transform="translate(72 93) scale(1 1)">
<path d="M-4 -4H1L7 0Q9 3 7 4H-4Z" fill="#C8281E"/>
<rect x="-4" y="3" width="12" height="2" rx="1" fill="#ffffff"/>
</g>
<path d="M16 74Q14 30 50 28Q86 30 84 74Z" fill="#6B3A1E" stroke="#111111" stroke-width="2.4"/>
<circle cx="30" cy="60" r="2.3" fill="#C8801E"/>
<circle cx="40" cy="44" r="2.3" fill="#3A1D0C"/>
<circle cx="62" cy="42" r="2.3" fill="#C8801E"/>
<circle cx="72" cy="58" r="2.3" fill="#3A1D0C"/>
<circle cx="66" cy="68" r="2.3" fill="#C8801E"/>
<circle cx="34" cy="70" r="2.3" fill="#3A1D0C"/>
<circle cx="52" cy="36" r="2.3" fill="#C8801E"/>
<circle cx="24" cy="68" r="2.3" fill="#3A1D0C"/>
<path d="M21 48Q26 27 50 26Q76 27 80 50Q74 58 69 49Q64 42 59 52Q54 62 49 50Q44 42 38 50Q32 58 28 48Q24 44 21 48Z" fill="#F4EAD0" stroke="#111111" stroke-width="2.2"/>
<circle cx="50" cy="22" r="4.2" fill="#C8281E" stroke="#111111" stroke-width="1.8"/>
<path d="M50 24Q38 24 35 15Q46 13 50 24ZM50 24Q62 24 65 15Q54 13 50 24Z" fill="#3D8B4A" stroke="#111111" stroke-width="1.6"/>
<g transform="translate(50 64) scale(2.1)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
''',
  'prodigal_bro': '''
<circle cx="50" cy="50" r="47" fill="#3C5FB0"/>
<rect x="24" y="8" width="52" height="74" rx="3" fill="#8A5426" stroke="#111111" stroke-width="2"/>
<rect x="30" y="14" width="40" height="68" rx="0" fill="#FFE08A"/>
<path d="M50 50V72M50 54L33 42M50 54L67 42M50 70L43 84M50 70L57 84" stroke="#C8281E" stroke-width="7"/>
<path d="M35 44L30 38M65 44L70 38" stroke="#FFC83D" stroke-width="6"/>
<g transform="translate(50 40) scale(1.5)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<rect x="12" y="82" width="76" height="14" rx="3" fill="#C98B4A" stroke="#111111" stroke-width="2"/>
<path d="M20 89H80" stroke="#8A5426" stroke-width="3"/>
<path d="M50 93Q43 88 46 85.5Q49 84 50 87Q51 84 54 85.5Q57 88 50 93Z" fill="#C8281E"/>
''',
  'more_is_more': '''
<circle cx="50" cy="50" r="47" fill="#3C5FB0"/>
<path d="M50 58Q33 30 24 16" stroke="#D94F8C" stroke-width="7"/>
<path d="M50 58Q26 52 10 38" stroke="#D94F8C" stroke-width="7"/>
<path d="M50 58Q34 54 10 62" stroke="#D94F8C" stroke-width="7"/>
<path d="M50 58Q41 76 24 84" stroke="#D94F8C" stroke-width="7"/>
<path d="M50 58Q59 30 76 16" stroke="#D94F8C" stroke-width="7"/>
<path d="M50 58Q66 52 90 38" stroke="#D94F8C" stroke-width="7"/>
<path d="M50 58Q74 54 90 62" stroke="#D94F8C" stroke-width="7"/>
<path d="M50 58Q67 76 76 84" stroke="#D94F8C" stroke-width="7"/>
<g transform="translate(24 16) rotate(0) scale(0.72)">
<rect x="-8" y="-1.6" width="16" height="3.2" rx="1" fill="#BDBDBD"/>
<rect x="-13" y="-6" width="6" height="12" rx="2" fill="#111111"/>
<rect x="7" y="-6" width="6" height="12" rx="2" fill="#111111"/>
</g>
<g transform="translate(10 38) rotate(0) scale(0.72)">
<rect x="-8" y="-1.6" width="16" height="3.2" rx="1" fill="#BDBDBD"/>
<rect x="-13" y="-6" width="6" height="12" rx="2" fill="#C8281E"/>
<rect x="7" y="-6" width="6" height="12" rx="2" fill="#C8281E"/>
</g>
<g transform="translate(10 62) rotate(0) scale(0.72)">
<rect x="-8" y="-1.6" width="16" height="3.2" rx="1" fill="#BDBDBD"/>
<rect x="-13" y="-6" width="6" height="12" rx="2" fill="#3D8B4A"/>
<rect x="7" y="-6" width="6" height="12" rx="2" fill="#3D8B4A"/>
</g>
<g transform="translate(24 84) rotate(0) scale(0.72)">
<rect x="-8" y="-1.6" width="16" height="3.2" rx="1" fill="#BDBDBD"/>
<rect x="-13" y="-6" width="6" height="12" rx="2" fill="#FF6A1F"/>
<rect x="7" y="-6" width="6" height="12" rx="2" fill="#FF6A1F"/>
</g>
<g transform="translate(76 16) rotate(0) scale(0.72)">
<rect x="-8" y="-1.6" width="16" height="3.2" rx="1" fill="#BDBDBD"/>
<rect x="-13" y="-6" width="6" height="12" rx="2" fill="#111111"/>
<rect x="7" y="-6" width="6" height="12" rx="2" fill="#111111"/>
</g>
<g transform="translate(90 38) rotate(0) scale(0.72)">
<rect x="-8" y="-1.6" width="16" height="3.2" rx="1" fill="#BDBDBD"/>
<rect x="-13" y="-6" width="6" height="12" rx="2" fill="#C8281E"/>
<rect x="7" y="-6" width="6" height="12" rx="2" fill="#C8281E"/>
</g>
<g transform="translate(90 62) rotate(0) scale(0.72)">
<rect x="-8" y="-1.6" width="16" height="3.2" rx="1" fill="#BDBDBD"/>
<rect x="-13" y="-6" width="6" height="12" rx="2" fill="#3D8B4A"/>
<rect x="7" y="-6" width="6" height="12" rx="2" fill="#3D8B4A"/>
</g>
<g transform="translate(76 84) rotate(0) scale(0.72)">
<rect x="-8" y="-1.6" width="16" height="3.2" rx="1" fill="#BDBDBD"/>
<rect x="-13" y="-6" width="6" height="12" rx="2" fill="#FF6A1F"/>
<rect x="7" y="-6" width="6" height="12" rx="2" fill="#FF6A1F"/>
</g>
<ellipse cx="50" cy="48" rx="20" ry="23" fill="#D94F8C" stroke="#111111" stroke-width="2.2"/>
<rect x="30.5" y="33" width="39" height="6.5" rx="2" fill="#C8281E"/>
<g transform="translate(50 51) scale(2.4)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
''',
  'benchmaxxing': '''
<circle cx="50" cy="50" r="47" fill="#24407F"/>
<path d="M50 78V100" stroke="#C8281E" stroke-width="46"/>
<path d="M27 34Q27 14 50 14Q73 14 73 34V58L66 74L56 82H44L34 74L27 58Z" fill="#FFC83D" stroke="#111111" stroke-width="2.4"/>
<path d="M50 75V81" stroke="#111111" stroke-width="2"/>
<path d="M32 62L39 69M68 62L61 69" stroke="#D79B12" stroke-width="2.2"/>
<rect x="26" y="24" width="48" height="7" rx="2" fill="#C8281E"/>
<path d="M33 38L45 41M67 38L55 41" stroke="#111111" stroke-width="3"/>
<circle cx="40" cy="45" r="2.5" fill="#111111"/>
<circle cx="60" cy="45" r="2.5" fill="#111111"/>
<path d="M41 63Q50 60 60 62" stroke="#111111" stroke-width="2.6"/>
<rect x="3" y="89.6" width="94" height="2.8" rx="1" fill="#BDBDBD"/>
<rect x="6" y="78" width="8" height="26" rx="2" fill="#F2B51D"/>
<rect x="86" y="78" width="8" height="26" rx="2" fill="#F2B51D"/>
<path d="M27 91H33M67 91H73" stroke="#FFC83D" stroke-width="9"/>
''',
};
