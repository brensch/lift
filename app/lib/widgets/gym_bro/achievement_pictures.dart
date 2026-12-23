/// The picture of each achievement, as the owner picked it: shapes a hundred
/// across, in the little of SVG that [Drawing] reads.
///
/// A plate has a hole through its middle, seven and a half round
/// (50, 50): keep faces and words clear of it, or make it a nose.
library;

const achievementPictures = <String, String>{
  'n00b': '''
<circle cx="50" cy="50" r="47" fill="#9ED3F0"/>
<rect x="0" y="58" width="100" height="50" rx="0" fill="#3D8B4A"/>
<g transform="translate(9 -4) scale(0.82)">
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
</g>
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
<circle cx="44" cy="26" r="2.3" fill="#111111"/>
<circle cx="55" cy="26" r="2.3" fill="#111111"/>
<path d="M44 32Q49.5 38 55 32" stroke="#111111" stroke-width="2"/>
<path d="M32 52L20 46M60 52L74 44" stroke="#111111" stroke-width="3"/>
''',
  'kilostreaker': '''
<circle cx="50" cy="50" r="47" fill="#2FB08C"/>
<path d="M4 46H20M2 58H16M6 70H18" stroke="#ffffff" stroke-width="3"/>
<path d="M44 82L36 89M57 82L66 87" stroke="#111111" stroke-width="4"/>
<g transform="translate(35 90)">
<path d="M-4 -4H1L7 0Q9 3 7 4H-4Z" fill="#C8281E"/>
<rect x="-4" y="3" width="12" height="2" rx="1" fill="#ffffff"/>
</g>
<g transform="translate(67 88)">
<path d="M-4 -4H1L7 0Q9 3 7 4H-4Z" fill="#C8281E"/>
<rect x="-4" y="3" width="12" height="2" rx="1" fill="#ffffff"/>
</g>
<path d="M32 58H68L76 84H24Z" fill="#111111"/>
<rect x="37" y="36.5" width="26" height="27" rx="9" stroke="#111111" stroke-width="6"/>
<rect x="37" y="58" width="26" height="8" rx="0" fill="#111111"/>
<text x="50" y="82" font-size="13" fill="#ffffff" text-anchor="middle">1kg</text>
<circle cx="43" cy="66" r="3.2" fill="#ffffff"/>
<circle cx="57" cy="66" r="3.2" fill="#ffffff"/>
<circle cx="44.5" cy="66" r="1.5" fill="#111111"/>
<circle cx="58.5" cy="66" r="1.5" fill="#111111"/>
''',
  'megastreaker': '''
<circle cx="50" cy="50" r="47" fill="#FF6A1F"/>
<rect x="26" y="24" width="42" height="61" rx="5" fill="#ffffff"/>
<path d="M68 44Q86 44 84 58Q82 70 68 70" stroke="#ffffff" stroke-width="6"/>
<text x="47" y="40" font-size="16" fill="#C8281E" text-anchor="middle">#1</text>
<text x="47" y="68" font-size="8.5" fill="#111111" text-anchor="middle">STREAK</text>
<text x="47" y="78" font-size="8.5" fill="#111111" text-anchor="middle">KID</text>
<path d="M38 19Q34 14 38 9M48 19Q44 14 48 9M58 19Q54 14 58 9" stroke="#ffffff" stroke-width="3"/>
''',
  'gigastreaker': '''
<circle cx="50" cy="50" r="47" fill="#141B3C"/>
<circle cx="50" cy="50" r="21" fill="#FFC83D"/>
<circle cx="39.5" cy="45.5" r="2.4" fill="#111111"/>
<circle cx="60.5" cy="45.5" r="2.4" fill="#111111"/>
<path d="M40 60Q50 69 60 60" stroke="#111111" stroke-width="2.5"/>
<rect x="31" y="34" width="38" height="6" rx="2" fill="#C8281E"/>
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
<g transform="translate(0 10)">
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
</g>
''',
  'nice': '''
<circle cx="50" cy="50" r="47" fill="#D94F8C"/>
<path d="M50 3A47 47 0 0 0 50 97A23.5 23.5 0 0 0 50 50A23.5 23.5 0 0 1 50 3Z" fill="#9B5DE5"/>
<circle cx="50" cy="26.5" r="6.5" fill="#9B5DE5"/>
<circle cx="50" cy="73.5" r="6.5" fill="#D94F8C"/>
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
<circle cx="38" cy="47" r="3" fill="#111111"/>
<circle cx="62" cy="47" r="3" fill="#111111"/>
<circle cx="44" cy="74" r="1.8" fill="#111111"/>
<circle cx="56" cy="74" r="1.8" fill="#111111"/>
<path d="M41 81Q50 88 59 81" stroke="#111111" stroke-width="2"/>
<path d="M34 41.8L42 42.8M66 41.8L58 42.8" stroke="#111111" stroke-width="2.2"/>
''',
  'curls_for_da_boys': '''
<circle cx="50" cy="50" r="47" fill="#24407F"/>
<path d="M50 66V100" stroke="#C8281E" stroke-width="30"/>
<path d="M39 74L20 86L25 64" stroke="#FFC83D" stroke-width="8"/>
<path d="M61 74L80 86L75 64" stroke="#FFC83D" stroke-width="8"/>
<g transform="translate(25 63) rotate(0) scale(1.05)">
<rect x="-8" y="-1.6" width="16" height="3.2" rx="1" fill="#BDBDBD"/>
<rect x="-13" y="-6" width="6" height="12" rx="2" fill="#BDBDBD"/>
<rect x="7" y="-6" width="6" height="12" rx="2" fill="#BDBDBD"/>
</g>
<g transform="translate(75 63) rotate(0) scale(1.05)">
<rect x="-8" y="-1.6" width="16" height="3.2" rx="1" fill="#BDBDBD"/>
<rect x="-13" y="-6" width="6" height="12" rx="2" fill="#BDBDBD"/>
<rect x="7" y="-6" width="6" height="12" rx="2" fill="#BDBDBD"/>
</g>
<rect x="20" y="58" width="10" height="10" rx="4" fill="#FFC83D" stroke="#111111" stroke-width="1.6"/>
<path d="M23.3 59V63M26.7 59V63" stroke="#111111" stroke-width="1.1"/>
<rect x="70" y="58" width="10" height="10" rx="4" fill="#FFC83D" stroke="#111111" stroke-width="1.6"/>
<path d="M73.3 59V63M76.7 59V63" stroke="#111111" stroke-width="1.1"/>
<g transform="translate(0 -5)">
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
<path d="M44 43Q51 47 57 42.5" stroke="#111111" stroke-width="2.2"/>
</g>
''',
  'first': '''
<circle cx="50" cy="50" r="47" fill="#FFC83D"/>
<rect x="12" y="10" width="76" height="46" rx="16.15" fill="#ffffff"/>
<path d="M30 55l-2 8l9 -8z" fill="#ffffff"/>
<text x="50" y="37" font-size="24" fill="#111111" text-anchor="middle">first</text>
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
<circle cx="82" cy="53" r="9" fill="#C8281E"/>
<text x="82" y="57" font-size="11" fill="#ffffff" text-anchor="middle">1</text>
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
<g transform="translate(-17 0)">
<circle cx="41" cy="25" r="9" fill="#C8281E"/>
<circle cx="51" cy="17" r="9" fill="#FFC83D"/>
<circle cx="62" cy="24" r="9" fill="#3D8B4A"/>
<path d="M42 34L49 46M51 26L50 46M61 33L51 46" stroke="#ffffff" stroke-width="1.2"/>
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
</g>
<circle cx="68" cy="36" r="6" fill="#9ED3F0"/>
<circle cx="76" cy="33" r="8" fill="#9ED3F0"/>
<circle cx="84" cy="37" r="5.5" fill="#9ED3F0"/>
<rect x="63" y="35" width="26" height="8" rx="4" fill="#9ED3F0"/>
<rect x="8" y="80.6" width="84" height="2.8" rx="1" fill="#BDBDBD"/>
<rect x="11" y="70" width="8" height="24" rx="2" fill="#BDBDBD"/>
<rect x="81" y="70" width="8" height="24" rx="2" fill="#BDBDBD"/>
''',
  'good_achievement': '''
<circle cx="50" cy="50" r="47" fill="#3C5FB0"/>
<path d="M50 10L59.4 35.1L86.1 36.3L65.2 52.9L72.3 78.7L50 64L27.7 78.7L34.8 52.9L13.9 36.3L40.6 35.1Z" fill="#FFC83D"/>
<circle cx="39" cy="42" r="2.6" fill="#111111"/>
<circle cx="61" cy="42" r="2.6" fill="#111111"/>
<path d="M41 58.5Q50 66.5 59 58.5" stroke="#111111" stroke-width="2.5"/>
<circle cx="36" cy="50" r="3" fill="#FF6A1F"/>
<circle cx="64" cy="50" r="3" fill="#FF6A1F"/>
<rect x="28" y="67.3" width="44" height="3.4" rx="0" fill="#D5D9DE" stroke="#111111" stroke-width="1.6"/>
<path d="M35 68V70M37 68V70M39 68V70M41 68V70M43 68V70M57 68V70M59 68V70M61 68V70M63 68V70M65 68V70" stroke="#7D848C" stroke-width="0.8"/>
<rect x="11.5" y="65.8" width="16" height="6.4" rx="1.2" fill="#BDC3CA" stroke="#111111" stroke-width="1.6"/>
<rect x="72.5" y="65.8" width="16" height="6.4" rx="1.2" fill="#BDC3CA" stroke="#111111" stroke-width="1.6"/>
<path d="M14 67.8H25M75 67.8H86" stroke="#ffffff" stroke-width="1.2"/>
<rect x="26" y="64" width="4" height="10" rx="1.2" fill="#8C939B" stroke="#111111" stroke-width="1.6"/>
<rect x="70" y="64" width="4" height="10" rx="1.2" fill="#8C939B" stroke="#111111" stroke-width="1.6"/>
''',
  'many_releases': '''
<circle cx="50" cy="50" r="47" fill="#3C5FB0"/>
<rect x="15.2" y="17" width="66" height="66" rx="14.52" fill="#DBDAD2"/>
<rect x="24.44" y="48.02" width="34.32" height="3.96" rx="0.66" fill="#111111"/>
<rect x="54.8" y="48.68" width="26.4" height="2.64" rx="0" fill="#111111"/>
<rect x="29.72" y="44.06" width="3.3" height="11.88" rx="0.99" fill="#111111"/>
<rect x="32.82" y="40.1" width="4.82" height="19.8" rx="0.99" fill="#111111"/>
<rect x="37.44" y="32.18" width="6.14" height="35.64" rx="0.99" fill="#FF4F00"/>
<rect x="43.38" y="26.9" width="6.8" height="46.2" rx="0.99" fill="#111111"/>
<rect x="49.98" y="26.9" width="6.8" height="46.2" rx="0.99" fill="#111111"/>
<circle cx="77" cy="25" r="16" fill="#ffffff"/>
<circle cx="77" cy="25" r="14" fill="#C8281E"/>
<text x="77" y="29.5" font-size="12" fill="#ffffff" text-anchor="middle">99+</text>
''',
  'vibe_peruser': '''
<circle cx="50" cy="50" r="47" fill="#6B3FA0"/>
<rect x="34" y="4" width="32" height="34" rx="6" fill="#111111"/>
<rect x="37" y="8" width="26" height="25" rx="2" fill="#9ED3F0"/>
<path d="M39 24H61V52Q61 62 70 62H84Q94 62 94 72V100H72V84H58Q39 84 39 66Z" fill="#ffffff" stroke="#111111" stroke-width="2"/>
<path d="M44 30H56M44 36H53M44 42H56M44 48H54M44 54H55M46 61H56M50 68H62M58 74H72M78 70H88M78 77H86M78 84H88M78 91H85" stroke="#8C8C86" stroke-width="2"/>
<path d="M24 88V100" stroke="#3C5FB0" stroke-width="16"/>
<g transform="translate(24 72) scale(1.5)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<ellipse cx="0" cy="4.4" rx="1.7" ry="2" fill="#111111"/>
</g>
''',
  'picky': '''
<circle cx="50" cy="50" r="47" fill="#24407F"/>
<rect x="48" y="12" width="44" height="66" rx="22" fill="#8A5426"/>
<rect x="52" y="16" width="36" height="58" rx="18" fill="#9ED3F0"/>
<circle cx="70" cy="44" r="13" fill="#3D8B4A"/>
<g transform="translate(70 43) scale(1.5)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.3"/>
</g>
<path d="M28 74V100" stroke="#C8281E" stroke-width="18"/>
<g transform="translate(28 50) scale(1.9)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<ellipse cx="0" cy="4.4" rx="1.7" ry="2" fill="#111111"/>
</g>
<path d="M32 74L46 62" stroke="#FFC83D" stroke-width="6"/>
<path d="M58 24L66 20" stroke="#ffffff" stroke-width="2.5"/>
''',
  'motivational_tweaker': '''
<circle cx="50" cy="50" r="47" fill="#D94F8C"/>
<path d="M44 88Q34 88 36 74Q36 66 40 60Q28 44 40 26Q54 10 74 20Q92 32 86 52Q82 64 74 70Q68 76 66 84Q60 96 48 90Z" fill="#FFC83D" stroke="#111111" stroke-width="2.4"/>
<path d="M50 34Q62 22 74 34Q80 46 70 56Q64 60 62 68" stroke="#D79B12" stroke-width="3"/>
<path d="M50 48Q58 40 62 48Q62 58 54 62Q46 60 50 48Z" fill="#8A5426" stroke="#111111" stroke-width="1.5"/>
<path d="M50 60Q56 58 56 66Q58 76 53 77Q48 76 50 68Z" fill="#E8A23A" stroke="#A9661A" stroke-width="1.5"/>
<g transform="translate(15 57) scale(1.05)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<ellipse cx="0" cy="4.4" rx="1.7" ry="2" fill="#111111"/>
</g>
<path d="M15 66V82M15 70L25 66" stroke="#FFC83D" stroke-width="4"/>
<path d="M15 82L11 92M15 82L19 92" stroke="#24407F" stroke-width="4"/>
<g transform="translate(27 59) rotate(-8) scale(0.52)">
<path d="M0 -4L24 -14V14L0 4Z" fill="#C8281E" stroke="#111111" stroke-width="2"/>
<rect x="-7" y="-5" width="8" height="10" rx="2" fill="#ffffff" stroke="#111111" stroke-width="2"/>
<ellipse cx="24" cy="0" rx="4" ry="14" fill="#8E1912" stroke="#111111" stroke-width="2"/>
<path d="M4 5L6 14H11L10 7" stroke="#111111" stroke-width="2.4"/>
</g>
<path d="M41 50L45 47" stroke="#111111" stroke-width="2"/>
''',
  'quiche': '''
<circle cx="50" cy="50" r="47" fill="#2FB08C"/>
<path d="M4 36H18M2 50H14M4 64H16" stroke="#ffffff" stroke-width="3.2"/>
<path d="M42 62L32 82L22 78M58 60L70 80L66 90" stroke="#111111" stroke-width="3"/>
<g transform="translate(21 79) scale(-1 1)">
<path d="M-4 -4H1L7 0Q9 3 7 4H-4Z" fill="#C8281E"/>
<rect x="-4" y="3" width="12" height="2" rx="1" fill="#ffffff"/>
</g>
<g transform="translate(68 91) scale(1 1)">
<path d="M-4 -4H1L7 0Q9 3 7 4H-4Z" fill="#C8281E"/>
<rect x="-4" y="3" width="12" height="2" rx="1" fill="#ffffff"/>
</g>
<g transform="translate(12 -2) rotate(-6 50 50) scale(.8)">
<path d="M6 44L66 22L92 40V72L6 72Z" fill="#FFE08A" stroke="#111111" stroke-width="2.2"/>
<path d="M6 44L66 22L88 40Z" fill="#F4B942" stroke="#111111" stroke-width="2.2"/>
<path d="M6 72H92V80H12Z" fill="#D98E3A" stroke="#111111" stroke-width="2.2"/>
<path d="M66 22Q70 14 75 20Q80 16 82 24Q89 22 88 30Q95 32 92 40L94 78Q90 83 84 80L83 42Z" fill="#D98E3A" stroke="#111111" stroke-width="2.2"/>
<circle cx="56" cy="33" r="2.6" fill="#3D8B4A"/>
<circle cx="68" cy="34" r="2.2" fill="#F6EFD8" stroke="#111111" stroke-width="1"/>
<circle cx="42" cy="38" r="2" fill="#3D8B4A"/>
<circle cx="52" cy="66" r="2.2" fill="#3D8B4A"/>
<circle cx="74" cy="52" r="2.4" fill="#3D8B4A"/>
<circle cx="70" cy="66" r="2" fill="#F6EFD8" stroke="#111111" stroke-width="1"/>
</g>
<g transform="translate(33 51) scale(1.65)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
<path d="M76 48L84 42" stroke="#111111" stroke-width="3"/>
<circle cx="86" cy="35" r="7.5" fill="#ffffff" stroke="#111111" stroke-width="2"/>
<rect x="84" y="24.5" width="4" height="4" rx="0" fill="#111111"/>
<path d="M86 30.5V35L89 37" stroke="#111111" stroke-width="1.6"/>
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
<path d="M50 62V100" stroke="#F2B51D" stroke-width="27"/>
<path d="M44 60L50 76L56 60" stroke="#C8281E" stroke-width="3"/>
<circle cx="50" cy="80" r="7.5" fill="#F2B51D" stroke="#111111" stroke-width="2"/>
<path d="M50 75.4L51.1 78.4L54.4 78.6L51.8 80.6L52.7 83.7L50 81.9L47.3 83.7L48.2 80.6L45.6 78.6L48.9 78.4Z" fill="#ffffff"/>
<g transform="translate(50 32) scale(1.8)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<rect x="-6" y="-1.6" width="5.4" height="3.4" rx="1" fill="#111111"/>
<rect x="0.6" y="-1.6" width="5.4" height="3.4" rx="1" fill="#111111"/>
<path d="M-2 -1H2" stroke="#111111" stroke-width="1"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
''',
  'magic_pudding': '''
<circle cx="50" cy="50" r="47" fill="#F4EAD0"/>
<path d="M22 89L34 84M27 91L42 85M35 93L50 86M45 94L60 87M56 94L69 87M65 92L76 86" stroke="#9A8F78" stroke-width="1.3"/>
<path d="M43 65L41.5 75L43 86" stroke="#111111" stroke-width="5.2"/>
<path d="M43 65L41.5 75L43 86" stroke="#8A4B22" stroke-width="2.4"/>
<path d="M57 65L58.5 75L57 86" stroke="#111111" stroke-width="5.2"/>
<path d="M57 65L58.5 75L57 86" stroke="#8A4B22" stroke-width="2.4"/>
<circle cx="41.7" cy="75" r="2.6" fill="#8A4B22" stroke="#111111" stroke-width="1.3"/>
<circle cx="58.3" cy="75" r="2.6" fill="#8A4B22" stroke="#111111" stroke-width="1.3"/>
<path d="M44.5 85L45 89.5H33.5Q32.5 87.5 36 86.8L41.5 84.5Z" fill="#8A4B22" stroke="#111111" stroke-width="1.4"/>
<path d="M55.5 85L55 89.5H66.5Q67.5 87.5 64 86.8L58.5 84.5Z" fill="#8A4B22" stroke="#111111" stroke-width="1.4"/>
<path d="M35.8 89V87.8M38 89V87.600M64.2 89V87.8M62 89V87.600" stroke="#111111" stroke-width="0.8"/>
<path d="M33 56L9.5 57.5L12 37" stroke="#111111" stroke-width="5.4"/>
<path d="M31 55Q30 38 21.5 38.5Q14 39 13.5 55.5Z" fill="#8A4B22" stroke="#111111" stroke-width="1.8"/>
<path d="M33 56L9.5 57.5L12 37" stroke="#8A4B22" stroke-width="2.4"/>
<path d="M17.5 45Q20.5 41.5 24.5 43.5M17.5 51.5Q21 53.5 25 51.5" stroke="#4A2410" stroke-width="1.3"/>
<path d="M8.5 37.5Q7.5 29.5 12 28.5Q19.5 27.5 19.5 32.5Q19.5 38 13.5 38Z" fill="#8A4B22" stroke="#111111" stroke-width="1.8"/>
<path d="M18.5 31.2H15M18.7 34H15.5" stroke="#111111" stroke-width="1.1"/>
<path d="M67 56L90.5 57.5L88 37" stroke="#111111" stroke-width="5.4"/>
<path d="M69 55Q70 38 78.5 38.5Q86 39 86.5 55.5Z" fill="#8A4B22" stroke="#111111" stroke-width="1.8"/>
<path d="M67 56L90.5 57.5L88 37" stroke="#8A4B22" stroke-width="2.4"/>
<path d="M82.5 45Q79.5 41.5 75.5 43.5M82.5 51.5Q79 53.5 75 51.5" stroke="#4A2410" stroke-width="1.3"/>
<path d="M91.5 37.5Q92.5 29.5 88 28.5Q80.5 27.5 80.5 32.5Q80.5 38 86.5 38Z" fill="#8A4B22" stroke="#111111" stroke-width="1.8"/>
<path d="M81.5 31.2H85M81.3 34H84.5" stroke="#111111" stroke-width="1.1"/>
<ellipse cx="50" cy="47" rx="21" ry="21.5" fill="#8A4B22" stroke="#111111" stroke-width="2.2"/>
<path d="M35.8 35.0L46.3 28.5M32.1 42.5L54.4 28.7M31.6 48.0L59.4 30.8M32.5 52.7L63.1 33.7M34.2 56.8L65.8 37.2M36.9 60.3L67.5 41.3M40.6 63.2L68.4 46.0M45.6 65.3L67.9 51.5M53.7 65.5L64.2 59.0" stroke="#6B3816" stroke-width="1.3"/>
<circle cx="33" cy="55" r="1.6" fill="#2A1408"/>
<circle cx="67" cy="54.5" r="1.7" fill="#2A1408"/>
<circle cx="37" cy="62.5" r="1.4" fill="#2A1408"/>
<circle cx="63.5" cy="62.3" r="1.4" fill="#2A1408"/>
<circle cx="39" cy="45" r="4.4" fill="#ffffff" stroke="#111111" stroke-width="1.5"/>
<circle cx="40.3" cy="45.8" r="1.9" fill="#111111"/>
<path d="M33 38.8L44 42.8" stroke="#111111" stroke-width="3.2"/>
<path d="M33.5 51.5Q37 53.5 40.5 51.8" stroke="#4A2410" stroke-width="1.3"/>
<circle cx="61" cy="45" r="4.4" fill="#ffffff" stroke="#111111" stroke-width="1.5"/>
<circle cx="59.7" cy="45.8" r="1.9" fill="#111111"/>
<path d="M67 38.8L56 42.8" stroke="#111111" stroke-width="3.2"/>
<path d="M66.5 51.5Q63 53.5 59.5 51.8" stroke="#4A2410" stroke-width="1.3"/>
<path d="M39 64Q43 58.5 50 59.8Q57 58.5 61 64" stroke="#111111" stroke-width="2.6"/>
<path d="M47 65.2Q50 64 53 65.2" stroke="#4A2410" stroke-width="1.3"/>
<path d="M30.5 34Q30.5 9.5 50 9.5Q69.5 9.5 69.5 34Z" fill="#ffffff" stroke="#111111" stroke-width="2.2"/>
<path d="M42 10.8Q50 7 58 10.8Q50 13.8 42 10.8Z" fill="#ffffff" stroke="#111111" stroke-width="1.5"/>
<path d="M62.5 16Q66 22 66.3 31M59.5 16Q62.8 22 63.2 31M56.5 17.5Q59.5 23 60 31" stroke="#8C8C86" stroke-width="1.1"/>
<rect x="26.5" y="32" width="47" height="6" rx="3" fill="#ffffff" stroke="#111111" stroke-width="2"/>
''',
  'prodigal_bro': '''
<circle cx="50" cy="50" r="47" fill="#3C5FB0"/>
<rect x="24" y="8" width="52" height="74" rx="3" fill="#8A5426" stroke="#111111" stroke-width="2"/>
<rect x="30" y="14" width="40" height="68" rx="0" fill="#FFE08A"/>
<path d="M50 50V72M50 54L33 42M50 54L67 42M50 70L43 84M50 70L57 84" stroke="#C8281E" stroke-width="7"/>
<path d="M35 44L30 38M65 44L70 38" stroke="#FFC83D" stroke-width="6"/>
<g transform="translate(50 31) scale(1.45)">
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
<circle cx="38.5" cy="46" r="2.7" fill="#111111"/>
<circle cx="61.5" cy="46" r="2.7" fill="#111111"/>
<path d="M41 60Q50 69 59 60" stroke="#111111" stroke-width="3"/>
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
  'new_year': '''
<circle cx="50" cy="50" r="47" fill="#24407F"/>
<path d="M17.4 30L22 30M16.7 31.7L19.9 34.9M15 32.5L15 37M13.3 31.7L10.1 34.9M12.6 30L8 30M13.3 28.3L10.1 25.1M15 27.6L15 23M16.7 28.3L19.9 25.1" stroke="#FFC83D" stroke-width="2"/>
<path d="M87.5 30L92 30M86.7 31.7L89.9 34.9M85 32.5L85 37M83.3 31.7L80.1 34.9M82.5 30L78 30M83.3 28.3L80.1 25.1M85 27.6L85 23M86.7 28.3L89.9 25.1" stroke="#D94F8C" stroke-width="2"/>
<rect x="33" y="8" width="5" height="50" rx="1" fill="#BDBDBD" stroke="#111111" stroke-width="1.5"/>
<rect x="62" y="8" width="5" height="50" rx="1" fill="#BDBDBD" stroke="#111111" stroke-width="1.5"/>
<path d="M35.5 10H64.5" stroke="#111111" stroke-width="3.4"/>
<path d="M35.5 10H64.5" stroke="#BDBDBD" stroke-width="1.7"/>
<rect x="14" y="21.6" width="72" height="2.8" rx="1" fill="#BDBDBD"/>
<rect x="17" y="12" width="6" height="22" rx="2" fill="#C8281E"/>
<rect x="77" y="12" width="6" height="22" rx="2" fill="#C8281E"/>
<circle cx="6.8" cy="43" r="4.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(6.8 42.1) scale(0.69)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="16.4" cy="43" r="4.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(16.4 42.1) scale(0.69)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="26" cy="43" r="4.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(26 42.1) scale(0.69)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="35.6" cy="43" r="4.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(35.6 42.1) scale(0.69)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="45.2" cy="43" r="4.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(45.2 42.1) scale(0.69)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="54.8" cy="43" r="4.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(54.8 42.1) scale(0.69)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="64.4" cy="43" r="4.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(64.4 42.1) scale(0.69)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="74" cy="43" r="4.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(74 42.1) scale(0.69)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="83.6" cy="43" r="4.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(83.6 42.1) scale(0.69)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="93.2" cy="43" r="4.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(93.2 42.1) scale(0.69)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="3.6" cy="51" r="5.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(3.6 49.9) scale(0.83)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="15.2" cy="51" r="5.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(15.2 49.9) scale(0.83)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="26.8" cy="51" r="5.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(26.8 49.9) scale(0.83)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="38.4" cy="51" r="5.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(38.4 49.9) scale(0.83)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="50" cy="51" r="5.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(50 49.9) scale(0.83)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="61.6" cy="51" r="5.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(61.6 49.9) scale(0.83)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="73.2" cy="51" r="5.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(73.2 49.9) scale(0.83)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="84.8" cy="51" r="5.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(84.8 49.9) scale(0.83)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="96.4" cy="51" r="5.8" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(96.4 49.9) scale(0.83)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="1.7" cy="60.5" r="6.9" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(1.7 59.2) scale(0.99)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="15.5" cy="60.5" r="6.9" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(15.5 59.2) scale(0.99)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="29.3" cy="60.5" r="6.9" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(29.3 59.2) scale(0.99)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="43.1" cy="60.5" r="6.9" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(43.1 59.2) scale(0.99)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="56.9" cy="60.5" r="6.9" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(56.9 59.2) scale(0.99)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="70.7" cy="60.5" r="6.9" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(70.7 59.2) scale(0.99)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="84.5" cy="60.5" r="6.9" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(84.5 59.2) scale(0.99)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="98.3" cy="60.5" r="6.9" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(98.3 59.2) scale(0.99)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="0.8" cy="71.5" r="8.2" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(0.8 70) scale(1.17)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="17.2" cy="71.5" r="8.2" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(17.2 70) scale(1.17)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="33.6" cy="71.5" r="8.2" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(33.6 70) scale(1.17)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="50" cy="71.5" r="8.2" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(50 70) scale(1.17)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="66.4" cy="71.5" r="8.2" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(66.4 70) scale(1.17)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="82.8" cy="71.5" r="8.2" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(82.8 70) scale(1.17)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="99.2" cy="71.5" r="8.2" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(99.2 70) scale(1.17)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="2" cy="84.5" r="9.6" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(2 82.7) scale(1.38)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="21.2" cy="84.5" r="9.6" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(21.2 82.7) scale(1.38)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="40.4" cy="84.5" r="9.6" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(40.4 82.7) scale(1.38)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="59.6" cy="84.5" r="9.6" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(59.6 82.7) scale(1.38)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="78.8" cy="84.5" r="9.6" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(78.8 82.7) scale(1.38)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="98" cy="84.5" r="9.6" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(98 82.7) scale(1.38)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="6" cy="99" r="11.2" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(6 96.9) scale(1.61)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="28" cy="99" r="11.2" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(28 96.9) scale(1.61)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="50" cy="99" r="11.2" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(50 96.9) scale(1.61)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="72" cy="99" r="11.2" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(72 96.9) scale(1.61)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.3"/>
</g>
<circle cx="94" cy="99" r="11.2" fill="#FFC83D" stroke="#111111" stroke-width="1.3"/>
<g transform="translate(94 96.9) scale(1.61)">
<circle cx="-2.6" cy="0" r="1.1" fill="#111111"/>
<circle cx="2.6" cy="0" r="1.1" fill="#111111"/>
<path d="M-3 5Q0 2 3 5" stroke="#111111" stroke-width="1.3"/>
</g>
''',
  'gymmas': '''
<circle cx="50" cy="50" r="47" fill="#3D8B4A"/>
<circle cx="14" cy="26" r="1.8" fill="#ffffff"/>
<circle cx="84" cy="24" r="1.8" fill="#ffffff"/>
<circle cx="24" cy="44" r="1.8" fill="#ffffff"/>
<circle cx="78" cy="44" r="1.8" fill="#ffffff"/>
<circle cx="34" cy="12" r="1.8" fill="#ffffff"/>
<circle cx="68" cy="10" r="1.8" fill="#ffffff"/>
<circle cx="12" cy="46" r="1.8" fill="#ffffff"/>
<circle cx="90" cy="44" r="1.8" fill="#ffffff"/>
<rect x="0" y="88" width="100" height="20" rx="0" fill="#ffffff"/>
<path d="M50 66V96" stroke="#C8281E" stroke-width="28"/>
<rect x="36" y="84" width="28" height="5" rx="0" fill="#111111"/>
<rect x="46" y="82.5" width="8" height="8" rx="1" fill="#FFC83D" stroke="#111111" stroke-width="1.5"/>
<circle cx="50" cy="36" r="16" fill="#FFC83D" stroke="#111111" stroke-width="2"/>
<path d="M34 38Q32 62 50 64Q68 62 66 38Q60 46 50 44Q40 46 34 38Z" fill="#ffffff" stroke="#111111" stroke-width="2"/>
<circle cx="43" cy="35" r="1.9" fill="#111111"/>
<circle cx="57" cy="35" r="1.9" fill="#111111"/>
<path d="M46 39.2Q50 42 54 39.2" stroke="#111111" stroke-width="2"/>
<path d="M34 28Q40 6 62 8Q74 10 76 24Q68 18 66 28Z" fill="#C8281E" stroke="#111111" stroke-width="2"/>
<rect x="31" y="25" width="38" height="7" rx="3.5" fill="#ffffff" stroke="#111111" stroke-width="2"/>
<circle cx="76" cy="25" r="4.5" fill="#ffffff" stroke="#111111" stroke-width="2"/>
<path d="M39 74L27 72M61 74L73 72" stroke="#C8281E" stroke-width="8"/>
<rect x="16" y="68.5" width="68" height="3.4" rx="1" fill="#BDBDBD" stroke="#111111" stroke-width="1.2"/>
<rect x="4" y="59" width="22" height="22" rx="2" fill="#C8281E" stroke="#111111" stroke-width="2"/>
<rect x="12.5" y="59" width="5" height="22" rx="0" fill="#FFC83D"/>
<rect x="4" y="67.5" width="22" height="5" rx="0" fill="#FFC83D"/>
<path d="M15 59Q5 49 7 58ZM15 59Q25 49 23 58Z" fill="#FFC83D" stroke="#111111" stroke-width="1.5"/>
<rect x="74" y="59" width="22" height="22" rx="2" fill="#C8281E" stroke="#111111" stroke-width="2"/>
<rect x="82.5" y="59" width="5" height="22" rx="0" fill="#FFC83D"/>
<rect x="74" y="67.5" width="22" height="5" rx="0" fill="#FFC83D"/>
<path d="M85 59Q75 49 77 58ZM85 59Q95 49 93 58Z" fill="#FFC83D" stroke="#111111" stroke-width="1.5"/>
<rect x="27" y="65" width="8" height="10" rx="4" fill="#ffffff" stroke="#111111" stroke-width="1.5"/>
<rect x="65" y="65" width="8" height="10" rx="4" fill="#ffffff" stroke="#111111" stroke-width="1.5"/>
''',
  'yapfessional': '''
<circle cx="50" cy="50" r="47" fill="#E9A83A"/>
<path d="M28 0H60V100H28Z" fill="#F6D27A"/>
<path d="M28 100V52H33V44H36V58H39V36H42V30H43V36H46V62H50V100Z" fill="#4A2A12"/>
<path d="M104 104H60Q56 98 54 88Q46 86 45 80Q43 76 46 73Q43 70 45 66Q46 63 44 61Q37 60 37 55Q39 47 49 40L56 24H104Z" fill="#D98E3A" stroke="#111111" stroke-width="2"/>
<path d="M104 104H60Q56 98 54 88Q46 86 45 80Q44 77 50 77Q57 78 60 74Q58 68 52 66Q46 66 48 62Q56 60 64 64Q74 66 80 58Q86 52 88 44H104Z" fill="#4A2A12"/>
<path d="M45 74Q50 70 58 73Q53 78 46 77Z" fill="#A5503A" stroke="#111111" stroke-width="1.2"/>
<path d="M58 84L56 88M66 78L64 83M74 82L72 87M66 90L64 94M82 70L80 75M78 92L76 96M86 82L84 87" stroke="#8A5426" stroke-width="1.5"/>
<path d="M52 30Q56 6 84 4Q104 6 104 30V40Q78 24 52 34Z" fill="#24304A" stroke="#111111" stroke-width="2"/>
<path d="M50 35Q76 20 104 38V29Q78 11 51 26Z" fill="#33436A" stroke="#111111" stroke-width="2"/>
<path d="M60 21L59 29M69 18L69 26M78 18L79 26M87 21L88 29" stroke="#24304A" stroke-width="1.6"/>
<path d="M80 44L104 47" stroke="#111111" stroke-width="2.5"/>
<circle cx="50" cy="49" r="8" fill="#1B1B22" stroke="#BDBDBD" stroke-width="2.5"/>
<circle cx="72" cy="43" r="11" fill="#1B1B22" stroke="#BDBDBD" stroke-width="2.8"/>
<path d="M59 45Q60 43 61 43" stroke="#BDBDBD" stroke-width="2.5"/>
<path d="M66 42Q68 36 74 36" stroke="#ffffff" stroke-width="2"/>
<path d="M47 46Q48 43 51 42" stroke="#ffffff" stroke-width="1.7"/>
<rect x="0" y="0" width="28" height="100" rx="0" fill="#111111"/>
<text x="18" y="39" font-size="19" fill="#ffffff" text-anchor="middle">Y</text>
<text x="18" y="57" font-size="19" fill="#ffffff" text-anchor="middle">A</text>
<text x="18" y="75" font-size="19" fill="#ffffff" text-anchor="middle">P</text>
''',
  'huge_bird': '''
<circle cx="50" cy="50" r="47" fill="#FF8A2B"/>
<circle cx="50" cy="70" r="36" fill="#FFC83D"/>
<g transform="rotate(-72 50 70)">
<rect x="48" y="22" width="4" height="8" rx="2" fill="#FFC83D"/>
</g>
<g transform="rotate(-48 50 70)">
<rect x="48" y="22" width="4" height="8" rx="2" fill="#FFC83D"/>
</g>
<g transform="rotate(-24 50 70)">
<rect x="48" y="22" width="4" height="8" rx="2" fill="#FFC83D"/>
</g>
<g transform="rotate(0 50 70)">
<rect x="48" y="22" width="4" height="8" rx="2" fill="#FFC83D"/>
</g>
<g transform="rotate(24 50 70)">
<rect x="48" y="22" width="4" height="8" rx="2" fill="#FFC83D"/>
</g>
<g transform="rotate(48 50 70)">
<rect x="48" y="22" width="4" height="8" rx="2" fill="#FFC83D"/>
</g>
<g transform="rotate(72 50 70)">
<rect x="48" y="22" width="4" height="8" rx="2" fill="#FFC83D"/>
</g>
<rect x="0" y="82" width="100" height="30" rx="0" fill="#3D8B4A"/>
<ellipse cx="50" cy="87" rx="26" ry="7" fill="#5B3416" stroke="#111111" stroke-width="2"/>
<g transform="translate(27 62) scale(-1.1 1.1)">
<g transform="translate(0 0) rotate(0) scale(1)">
<path d="M-17 12L-17 0Q-6 -16 4 -4L6 -16Q4 -24 11 -24Q19 -24 17 -15L15 4Q14 12 4 12Z" fill="#C9725A" stroke="#111111" stroke-width="2"/>
<path d="M5 -21L11 -20M-8 0Q-3 -5 2 -1" stroke="#111111" stroke-width="1.5"/>
</g>
</g>
<g transform="translate(73 60) rotate(0) scale(1.1)">
<path d="M-17 12L-17 0Q-6 -16 4 -4L6 -16Q4 -24 11 -24Q19 -24 17 -15L15 4Q14 12 4 12Z" fill="#C9725A" stroke="#111111" stroke-width="2"/>
<path d="M5 -21L11 -20M-8 0Q-3 -5 2 -1" stroke="#111111" stroke-width="1.5"/>
</g>
<path d="M92 84Q82 98 66 91Q50 85 50 70Q50 60 47 50Q44 40 50 28" stroke="#111111" stroke-width="25"/>
<path d="M92 84Q82 98 66 91Q50 85 50 70Q50 60 47 50Q44 40 50 28" stroke="#C9725A" stroke-width="21"/>
<path d="M83 84L90 96M74 82L74 97M63 77L57 90M60 69L41 75M60 61L40 65M58 53L38 57" stroke="#8F4636" stroke-width="2"/>
<path d="M39.5 58Q49 62 60 54L60.5 63Q50 69 40.5 66Z" fill="#E39A84" stroke="#8F4636" stroke-width="1.5"/>
<circle cx="43" cy="30.5" r="5.6" fill="#ffffff" stroke="#111111" stroke-width="1.6"/>
<circle cx="57" cy="30.5" r="5.6" fill="#ffffff" stroke="#111111" stroke-width="1.6"/>
<circle cx="44.5" cy="31.5" r="2.4" fill="#111111"/>
<circle cx="55.5" cy="31.5" r="2.4" fill="#111111"/>
<path d="M36 22.5L47 25.5M64 22.5L53 25.5" stroke="#111111" stroke-width="2.6"/>
<path d="M43.5 38Q50 39.5 56.5 38Q55 42 50 42Q45 42 43.5 38Z" fill="#111111"/>
<rect x="39" y="16.5" width="22" height="4.5" rx="1.5" fill="#C8281E" stroke="#111111" stroke-width="1.2"/>
''',
  'huge_owl': '''
<circle cx="50" cy="50" r="47" fill="#2B2366"/>
<circle cx="82" cy="24" r="8" fill="#FFF1BF"/>
<circle cx="85.5" cy="21.5" r="7.2" fill="#2B2366"/>
<path d="M16 27.4L16.6 29.1L18.5 29.2L17 30.3L17.5 32.1L16 31.1L14.5 32.1L15 30.3L13.5 29.2L15.4 29.1Z" fill="#FFF1BF"/>
<g transform="translate(-7 3)">
<path d="M32 9.4L32.6 11.1L34.5 11.2L33 12.3L33.5 14.1L32 13.1L30.5 14.1L31 12.3L29.5 11.2L31.4 11.1Z" fill="#FFF1BF"/>
</g>
<path d="M90 41.4L90.6 43.1L92.5 43.2L91 44.3L91.5 46.1L90 45.1L88.5 46.1L89 44.3L87.5 43.2L89.4 43.1Z" fill="#FFF1BF"/>
<path d="M56 6.4L56.6 8.1L58.5 8.2L57 9.3L57.5 11.1L56 10.1L54.5 11.1L55 9.3L53.5 8.2L55.4 8.1Z" fill="#FFF1BF"/>
<path d="M10 47.4L10.6 49.1L12.5 49.2L11 50.3L11.5 52.1L10 51.1L8.5 52.1L9 50.3L7.5 49.2L9.4 49.1Z" fill="#FFF1BF"/>
<rect x="4" y="85.6" width="92" height="2.8" rx="1" fill="#BDBDBD"/>
<rect x="7" y="76" width="6" height="22" rx="2" fill="#C8281E"/>
<rect x="87" y="76" width="6" height="22" rx="2" fill="#C8281E"/>
<g transform="translate(25 64) scale(-1.05 1.05)">
<g transform="translate(0 0) rotate(0) scale(1)">
<path d="M-17 12L-17 0Q-6 -16 4 -4L6 -16Q4 -24 11 -24Q19 -24 17 -15L15 4Q14 12 4 12Z" fill="#8A5426" stroke="#111111" stroke-width="2"/>
<path d="M5 -21L11 -20M-8 0Q-3 -5 2 -1" stroke="#111111" stroke-width="1.5"/>
</g>
</g>
<g transform="translate(75 64) rotate(0) scale(1.05)">
<path d="M-17 12L-17 0Q-6 -16 4 -4L6 -16Q4 -24 11 -24Q19 -24 17 -15L15 4Q14 12 4 12Z" fill="#8A5426" stroke="#111111" stroke-width="2"/>
<path d="M5 -21L11 -20M-8 0Q-3 -5 2 -1" stroke="#111111" stroke-width="1.5"/>
</g>
<path d="M32 13L42 19.5H58L68 13Q70 32 67 54Q70 86 50 87Q30 86 33 54Q30 32 32 13Z" fill="#8A5426" stroke="#111111" stroke-width="2"/>
<ellipse cx="50" cy="71" rx="11" ry="13" fill="#F4EAD0"/>
<path d="M45 66L47 68L49 66M51 66L53 68L55 66M45 73L47 75L49 73M51 73L53 75L55 73" stroke="#8A5426" stroke-width="1.5"/>
<circle cx="41.5" cy="31.5" r="9" fill="#ffffff" stroke="#111111" stroke-width="2"/>
<circle cx="58.5" cy="31.5" r="9" fill="#ffffff" stroke="#111111" stroke-width="2"/>
<circle cx="41.5" cy="31.5" r="5.5" fill="#FFC83D"/>
<circle cx="58.5" cy="31.5" r="5.5" fill="#FFC83D"/>
<circle cx="41.5" cy="31.5" r="3" fill="#111111"/>
<circle cx="58.5" cy="31.5" r="3" fill="#111111"/>
<path d="M47.5 37H52.5L50 42Z" fill="#FF6A1F" stroke="#111111" stroke-width="1.5"/>
<path d="M43 87V84M46 87V84M54 87V84M57 87V84" stroke="#FF6A1F" stroke-width="3"/>
''',
  'da_club': '''
<circle cx="50" cy="50" r="47" fill="#17102E"/>
<path d="M50 30L-6 74L14 104Z" fill="#6B3FA0"/>
<path d="M50 30L106 74L86 104Z" fill="#1E6F8C"/>
<path d="M50 30L30 104H70Z" fill="#8E2A5E"/>
<path d="M50 0V14" stroke="#BDBDBD" stroke-width="2"/>
<circle cx="50" cy="32" r="20" fill="#D5DCE4" stroke="#111111" stroke-width="2"/>
<path d="M50 12V52M30 32H70M33 22H67M33 42H67" stroke="#7D8794" stroke-width="1.3"/>
<ellipse cx="50" cy="32" rx="10" ry="20" stroke="#7D8794" stroke-width="1.3"/>
<rect x="37" y="24" width="5" height="6" rx="0" fill="#D94F8C"/>
<rect x="52" y="34" width="6" height="6" rx="0" fill="#2FB08C"/>
<rect x="42" y="44" width="6" height="5" rx="0" fill="#FFC83D"/>
<rect x="58" y="24" width="5" height="6" rx="0" fill="#ffffff"/>
<rect x="43" y="14" width="5" height="6" rx="0" fill="#9ED3F0"/>
<path d="M24 17L25.2 20.3L28.8 20.5L26 22.6L26.9 26L24 24.1L21.1 26L22 22.6L19.2 20.5L22.8 20.3Z" fill="#ffffff"/>
<path d="M80 30L81 32.6L83.8 32.8L81.6 34.5L82.4 37.2L80 35.7L77.6 37.2L78.4 34.5L76.2 32.8L79 32.6Z" fill="#ffffff"/>
<path d="M74 9L74.7 11L76.9 11.1L75.2 12.4L75.8 14.4L74 13.3L72.2 14.4L72.8 12.4L71.1 11.1L73.3 11Z" fill="#ffffff"/>
<rect x="12" y="64.6" width="76" height="2.8" rx="1" fill="#BDBDBD"/>
<rect x="15" y="55" width="6" height="22" rx="2" fill="#FFC83D"/>
<rect x="79" y="55" width="6" height="22" rx="2" fill="#FFC83D"/>
<text x="50" y="88" font-size="17" fill="#ffffff" text-anchor="middle">1000</text>
''',
  'infinite_growth': '''
<circle cx="50" cy="50" r="47" fill="#3C5FB0"/>
<rect x="0" y="78" width="100" height="40" rx="0" fill="#24407F"/>
<g transform="translate(18 68) scale(-1.3 1.3)">
<g transform="translate(0 0) rotate(0) scale(1)">
<path d="M-17 12L-17 0Q-6 -16 4 -4L6 -16Q4 -24 11 -24Q19 -24 17 -15L15 4Q14 12 4 12Z" fill="#FFC83D" stroke="#111111" stroke-width="2"/>
<path d="M5 -21L11 -20M-8 0Q-3 -5 2 -1" stroke="#111111" stroke-width="1.5"/>
</g>
</g>
<g transform="translate(82 68) rotate(0) scale(1.3)">
<path d="M-17 12L-17 0Q-6 -16 4 -4L6 -16Q4 -24 11 -24Q19 -24 17 -15L15 4Q14 12 4 12Z" fill="#FFC83D" stroke="#111111" stroke-width="2"/>
<path d="M5 -21L11 -20M-8 0Q-3 -5 2 -1" stroke="#111111" stroke-width="1.5"/>
</g>
<path d="M30 104V80Q32 68 50 68Q68 68 70 80V104Z" fill="#D94F8C" stroke="#111111" stroke-width="2.2"/>
<path d="M39 84Q45 89 50 84Q55 89 61 84" stroke="#A33468" stroke-width="2.2"/>
<path d="M27 46Q23 8 50 7Q77 8 73 46L69 60H31Z" fill="#A8692F" stroke="#111111" stroke-width="2"/>
<ellipse cx="50" cy="43" rx="20.5" ry="24.5" fill="#FFC83D" stroke="#111111" stroke-width="2"/>
<path d="M29.5 41Q30 19 50 18Q70 19 70.5 41Q65 27 50 24Q35 27 29.5 41Z" fill="#A8692F"/>
<path d="M50 8V23" stroke="#7A4A1E" stroke-width="1.4"/>
<ellipse cx="70" cy="58" rx="5.4" ry="5.8" fill="#A8692F" stroke="#111111" stroke-width="1.6"/>
<path d="M67.3 56.5Q70 60.5 72.7 56.5" stroke="#7A4A1E" stroke-width="1.2"/>
<ellipse cx="72" cy="66" rx="6" ry="6.4" fill="#A8692F" stroke="#111111" stroke-width="1.6"/>
<path d="M69 64.5Q72 68.5 75 64.5" stroke="#7A4A1E" stroke-width="1.2"/>
<ellipse cx="72" cy="75" rx="6" ry="6.4" fill="#A8692F" stroke="#111111" stroke-width="1.6"/>
<path d="M69 73.5Q72 77.5 75 73.5" stroke="#7A4A1E" stroke-width="1.2"/>
<ellipse cx="70" cy="84" rx="5.4" ry="5.8" fill="#A8692F" stroke="#111111" stroke-width="1.6"/>
<path d="M67.3 82.5Q70 86.5 72.7 82.5" stroke="#7A4A1E" stroke-width="1.2"/>
<ellipse cx="68" cy="91.5" rx="4.4" ry="4.8" fill="#A8692F" stroke="#111111" stroke-width="1.6"/>
<path d="M65.8 90Q68 94 70.2 90" stroke="#7A4A1E" stroke-width="1.2"/>
<path d="M34 31L46 37M66 31L54 37" stroke="#111111" stroke-width="3.2"/>
<circle cx="39.5" cy="41" r="2.8" fill="#111111"/>
<circle cx="60.5" cy="41" r="2.8" fill="#111111"/>
<path d="M40 64.5Q42 58.5 50 58.5Q58 58.5 60 64.5Q50 61 40 64.5Z" fill="#111111" stroke="#111111" stroke-width="1.5"/>
<path d="M45 60.5H55" stroke="#ffffff" stroke-width="1.5"/>
''',
  'best_gym_bros': '''
<circle cx="50" cy="50" r="47" fill="#9ED3F0"/>
<path d="M-10 62L50 28L110 62V110H-10Z" fill="#8C8C86"/>
<path d="M68.1 64.55V78.55M77.1 64.55V80.55" stroke="#24407F" stroke-width="7"/>
<path d="M72.1 46.55V59.55" stroke="#3C5FB0" stroke-width="17"/>
<path d="M80.1 43.55L86.1 53.55L77.1 54.55" stroke="#FFC83D" stroke-width="5"/>
<path d="M64.1 43.55L60.1 53.55L69.1 53.55" stroke="#FFC83D" stroke-width="5"/>
<g transform="translate(72.1 33.55) scale(1.3)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#3C5FB0"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<rect x="67.6" y="45.55" width="9" height="14" rx="2" fill="#111111"/>
<rect x="69.1" y="47.05" width="6" height="10.5" rx="1" fill="#9ED3F0"/>
<path d="M29 103.3L29 91.6" stroke="#111111" stroke-width="3.5"/>
<path d="M55.7 88L55.7 76.3" stroke="#111111" stroke-width="3.5"/>
<path d="M23.6 100.2L34.5 106.5" stroke="#111111" stroke-width="3.5"/>
<path d="M50.2 84.8L61.1 91.2" stroke="#111111" stroke-width="3.5"/>
<path d="M21.6 90.9L31.8 96.8L31.8 93.2L21.6 87.3Z" fill="#111111" stroke="#111111" stroke-width="1.6"/>
<path d="M31.8 96.8L67 76.5L67 72.9L31.8 93.2Z" fill="#1C1C1C" stroke="#111111" stroke-width="1.6"/>
<path d="M21.6 87.3L56.8 67.1L67 72.9L31.8 93.2Z" fill="#3A3A3A" stroke="#111111" stroke-width="1.6"/>
<path d="M36.9 78.1L22.8 81.7L21.2 99.7" stroke="#24407F" stroke-width="6.5"/>
<path d="M43.1 77.2L52.5 71.8" stroke="#C8281E" stroke-width="13"/>
<path d="M43.1 81.7L33.7 88L33 106.5" stroke="#24407F" stroke-width="6.5"/>
<g transform="translate(58.79 66.3) scale(0.95)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.2"/>
</g>
<path d="M32.2 50.6L32 48.6L31.3 46.8L30.3 45.6L28.9 44.8L27.3 44.5L25.5 44.8L23.6 45.7L21.6 47L19.8 48.8L18.2 50.9L16.8 53.3L15.8 55.8L15.2 58.2L14.9 60.5L15.2 62.6L15.8 64.4L16.8 65.6L18.2 66.4L19.8 66.7L21.6 66.4L23.6 65.5L25.5 64.2L27.3 62.4L28.9 60.3L30.3 57.9L31.3 55.4L32 53Z" fill="#8E1912" stroke="#8E1912" stroke-width="1.6"/>
<path d="M33.2 51.2L33 49.2L32.3 47.4L31.3 46.1L29.9 45.4L28.3 45.1L26.5 45.4L24.6 46.3L22.7 47.6L20.8 49.4L19.2 51.5L17.8 53.9L16.8 56.3L16.2 58.8L16 61.1L16.2 63.2L16.8 64.9L17.8 66.2L19.2 67L20.8 67.3L22.7 66.9L24.6 66.1L26.5 64.7L28.3 63L29.9 60.8L31.3 58.5L32.3 56L33 53.6Z" fill="#8E1912" stroke="#8E1912" stroke-width="1.6"/>
<path d="M34.2 51.8L34 49.7L33.4 48L32.3 46.7L31 45.9L29.3 45.7L27.5 46L25.6 46.9L23.7 48.2L21.9 50L20.2 52.1L18.9 54.5L17.8 56.9L17.2 59.4L17 61.7L17.2 63.8L17.8 65.5L18.9 66.8L20.2 67.6L21.9 67.8L23.7 67.5L25.6 66.7L27.5 65.3L29.3 63.5L31 61.4L32.3 59.1L33.4 56.6L34 54.1Z" fill="#8E1912" stroke="#8E1912" stroke-width="1.6"/>
<path d="M35.2 52.4L35 50.3L34.4 48.6L33.3 47.3L32 46.5L30.3 46.3L28.5 46.6L26.6 47.5L24.7 48.8L22.9 50.6L21.2 52.7L19.9 55.1L18.9 57.5L18.2 60L18 62.3L18.2 64.4L18.9 66.1L19.9 67.4L21.2 68.2L22.9 68.4L24.7 68.1L26.6 67.3L28.5 65.9L30.3 64.1L32 62L33.3 59.7L34.4 57.2L35 54.7Z" fill="#8E1912" stroke="#8E1912" stroke-width="1.6"/>
<path d="M32.2 50.6L32 48.6L31.3 46.8L30.3 45.6L28.9 44.8L27.3 44.5L25.5 44.8L23.6 45.7L21.6 47L19.8 48.8L18.2 50.9L16.8 53.3L15.8 55.8L15.2 58.2L14.9 60.5L15.2 62.6L15.8 64.4L16.8 65.6L18.2 66.4L19.8 66.7L21.6 66.4L23.6 65.5L25.5 64.2L27.3 62.4L28.9 60.3L30.3 57.9L31.3 55.4L32 53Z" stroke="#111111" stroke-width="1.6"/>
<path d="M36.1 52.9L35.9 50.8L35.2 49.1L34.2 47.8L32.8 47L31.2 46.8L29.4 47.1L27.5 47.9L25.6 49.3L23.7 51.1L22.1 53.2L20.7 55.5L19.7 58L19.1 60.5L18.9 62.8L19.1 64.9L19.7 66.6L20.7 67.9L22.1 68.7L23.7 68.9L25.6 68.6L27.5 67.8L29.4 66.4L31.2 64.6L32.8 62.5L34.2 60.2L35.2 57.7L35.9 55.2Z" fill="#C8281E" stroke="#111111" stroke-width="1.6"/>
<path d="M32.8 54.8L32.7 53.5L32.3 52.4L31.6 51.6L30.8 51.1L29.8 51L28.7 51.2L27.5 51.7L26.3 52.5L25.2 53.7L24.1 55L23.3 56.4L22.7 58L22.3 59.5L22.1 60.9L22.3 62.2L22.7 63.3L23.3 64.1L24.1 64.6L25.2 64.7L26.3 64.5L27.5 64L28.7 63.2L29.8 62L30.8 60.7L31.6 59.3L32.3 57.7L32.7 56.2Z" fill="#C8281E" stroke="#8E1912" stroke-width="1.3"/>
<path d="M29.2 56.9L29.2 56.4L29 56.1L28.8 55.8L28.5 55.7L28.2 55.6L27.9 55.7L27.5 55.9L27.1 56.1L26.7 56.5L26.4 56.9L26.1 57.4L25.9 57.9L25.8 58.4L25.7 58.8L25.8 59.3L25.9 59.6L26.1 59.9L26.4 60L26.7 60.1L27.1 60L27.5 59.8L27.9 59.6L28.2 59.2L28.5 58.8L28.8 58.3L29 57.8L29.2 57.3Z" fill="#BDBDBD" stroke="#111111" stroke-width="1"/>
<path d="M27.5 57.9L69 81.7" stroke="#111111" stroke-width="4.2"/>
<path d="M27.5 57.9L69 81.7" stroke="#BDBDBD" stroke-width="2.4"/>
<path d="M46.3 69.1L36.1 71.3L39.2 64.6" stroke="#FFC83D" stroke-width="4.5"/>
<path d="M57.2 75.4L56.4 83L58 75.4" stroke="#FFC83D" stroke-width="4.5"/>
<path d="M78.4 77.2L78.2 75.1L77.5 73.4L76.5 72.1L75.1 71.3L73.5 71.1L71.7 71.4L69.8 72.3L67.8 73.6L66 75.4L64.4 77.5L63 79.8L62 82.3L61.4 84.8L61.1 87.1L61.4 89.2L62 90.9L63 92.2L64.4 93L66 93.2L67.8 92.9L69.8 92L71.7 90.7L73.5 88.9L75.1 86.8L76.5 84.5L77.5 82L78.2 79.5Z" fill="#8E1912" stroke="#8E1912" stroke-width="1.6"/>
<path d="M79.4 77.8L79.2 75.7L78.5 74L77.5 72.7L76.1 71.9L74.5 71.7L72.7 72L70.8 72.8L68.9 74.2L67 76L65.4 78.1L64 80.4L63 82.9L62.4 85.4L62.2 87.7L62.4 89.8L63 91.5L64 92.8L65.4 93.6L67 93.8L68.9 93.5L70.8 92.6L72.7 91.3L74.5 89.5L76.1 87.4L77.5 85L78.5 82.6L79.2 80.1Z" fill="#8E1912" stroke="#8E1912" stroke-width="1.6"/>
<path d="M80.4 78.4L80.2 76.3L79.5 74.6L78.5 73.3L77.2 72.5L75.5 72.3L73.7 72.6L71.8 73.4L69.9 74.8L68.1 76.5L66.4 78.7L65.1 81L64 83.5L63.4 85.9L63.2 88.3L63.4 90.3L64 92.1L65.1 93.4L66.4 94.1L68.1 94.4L69.9 94.1L71.8 93.2L73.7 91.9L75.5 90.1L77.2 88L78.5 85.6L79.5 83.2L80.2 80.7Z" fill="#8E1912" stroke="#8E1912" stroke-width="1.6"/>
<path d="M81.4 79L81.2 76.9L80.6 75.1L79.5 73.9L78.2 73.1L76.5 72.8L74.7 73.2L72.8 74L70.9 75.4L69.1 77.1L67.4 79.3L66.1 81.6L65 84.1L64.4 86.5L64.2 88.9L64.4 90.9L65 92.7L66.1 93.9L67.4 94.7L69.1 95L70.9 94.7L72.8 93.8L74.7 92.5L76.5 90.7L78.2 88.6L79.5 86.2L80.6 83.7L81.2 81.3Z" fill="#8E1912" stroke="#8E1912" stroke-width="1.6"/>
<path d="M78.4 77.2L78.2 75.1L77.5 73.4L76.5 72.1L75.1 71.3L73.5 71.1L71.7 71.4L69.8 72.3L67.8 73.6L66 75.4L64.4 77.5L63 79.8L62 82.3L61.4 84.8L61.1 87.1L61.4 89.2L62 90.9L63 92.2L64.4 93L66 93.2L67.8 92.9L69.8 92L71.7 90.7L73.5 88.9L75.1 86.8L76.5 84.5L77.5 82L78.2 79.5Z" stroke="#111111" stroke-width="1.6"/>
<path d="M82.3 79.5L82.1 77.4L81.4 75.6L80.4 74.4L79 73.6L77.4 73.3L75.6 73.6L73.7 74.5L71.8 75.8L69.9 77.6L68.3 79.7L66.9 82.1L65.9 84.6L65.3 87L65.1 89.3L65.3 91.4L65.9 93.2L66.9 94.4L68.3 95.2L69.9 95.5L71.8 95.2L73.7 94.3L75.6 93L77.4 91.2L79 89.1L80.4 86.7L81.4 84.2L82.1 81.8Z" fill="#C8281E" stroke="#111111" stroke-width="1.6"/>
<path d="M79 81.3L78.9 80L78.5 79L77.8 78.2L77 77.7L76 77.5L74.9 77.7L73.7 78.3L72.5 79.1L71.4 80.2L70.3 81.5L69.5 83L68.9 84.5L68.5 86L68.3 87.5L68.5 88.8L68.9 89.8L69.5 90.6L70.3 91.1L71.4 91.3L72.5 91.1L73.7 90.5L74.9 89.7L76 88.6L77 87.3L77.8 85.8L78.5 84.3L78.9 82.8Z" fill="#C8281E" stroke="#8E1912" stroke-width="1.3"/>
<path d="M75.4 83.4L75.3 83L75.2 82.6L75 82.4L74.7 82.2L74.4 82.2L74.1 82.2L73.7 82.4L73.3 82.7L72.9 83L72.6 83.5L72.3 83.9L72.1 84.4L72 84.9L71.9 85.4L72 85.8L72.1 86.2L72.3 86.4L72.6 86.6L72.9 86.6L73.3 86.6L73.7 86.4L74.1 86.1L74.4 85.8L74.7 85.3L75 84.9L75.2 84.4L75.3 83.9Z" fill="#BDBDBD" stroke="#111111" stroke-width="1"/>
''',
  'tour_de_france': '''
<circle cx="50" cy="50" r="47" fill="#9ED3F0"/>
<path d="M-4 70L22 34L40 58L62 26L104 74Z" fill="#7FB08A"/>
<path d="M54 38L62 26L71 36L66 40L62 36L58 41Z" fill="#ffffff"/>
<rect x="0" y="80" width="100" height="30" rx="0" fill="#8C8C86"/>
<path d="M10 90H26M40 90H56M70 90H86" stroke="#ffffff" stroke-width="2"/>
<circle cx="26" cy="68" r="15" fill="#C8281E" stroke="#111111" stroke-width="2.4"/>
<circle cx="26" cy="68" r="9" stroke="#ffffff" stroke-width="1.8"/>
<circle cx="26" cy="68" r="3" fill="#BDBDBD" stroke="#111111" stroke-width="1.2"/>
<circle cx="76" cy="68" r="15" fill="#3C5FB0" stroke="#111111" stroke-width="2.4"/>
<circle cx="76" cy="68" r="9" stroke="#ffffff" stroke-width="1.8"/>
<circle cx="76" cy="68" r="3" fill="#BDBDBD" stroke="#111111" stroke-width="1.2"/>
<path d="M26 68L40 50H66L50 69ZM40 50L38 45M50 69L40 50M76 68L65 45L71 43" stroke="#111111" stroke-width="3"/>
<path d="M34 45H43" stroke="#111111" stroke-width="4"/>
<path d="M40 42L52 56L49 70" stroke="#24407F" stroke-width="7"/>
<path d="M40 41L56 32" stroke="#FFC83D" stroke-width="14"/>
<path d="M56 34L70 44" stroke="#FFC83D" stroke-width="5"/>
<g transform="translate(61 20) scale(1.3)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy="0.2" r="1" fill="#111111"/>
<circle cx="2.7" cy="0.2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<path d="M51 16Q53 6 63 7Q72 9 72 17Z" fill="#ffffff" stroke="#111111" stroke-width="1.8"/>
''',
  'grim_spotter': '''
<circle cx="50" cy="50" r="47" fill="#6B3FA0"/>
<circle cx="22" cy="22" r="10" fill="#FFF1BF"/>
<path d="M-10 62L50 28L110 62V110H-10Z" fill="#3A2766"/>
<path d="M80 70L84 20" stroke="#8A5426" stroke-width="3.6"/>
<path d="M87 23Q72 5 46 15Q69 15 82 30Z" fill="#BDBDBD" stroke="#111111" stroke-width="1.8"/>
<path d="M28.4 104.7L28.4 92.3" stroke="#111111" stroke-width="3.5"/>
<path d="M56.5 88.5L56.5 76.2" stroke="#111111" stroke-width="3.5"/>
<path d="M22.6 101.3L34.2 108" stroke="#111111" stroke-width="3.5"/>
<path d="M50.7 85.2L62.3 91.8" stroke="#111111" stroke-width="3.5"/>
<path d="M20.6 91.6L31.3 97.8L31.3 94L20.6 87.8Z" fill="#111111" stroke="#111111" stroke-width="1.6"/>
<path d="M31.3 97.8L68.5 76.4L68.5 72.6L31.3 94Z" fill="#1C1C1C" stroke="#111111" stroke-width="1.6"/>
<path d="M20.6 87.8L57.8 66.4L68.5 72.6L31.3 94Z" fill="#3A3A3A" stroke="#111111" stroke-width="1.6"/>
<path d="M39.2 73.8L20.2 81.8L15.2 99L16.9 98L21 106.1L23.5 102.8L27.6 110.8L30.1 107.5L33.4 111.3L38.3 91.3L54.9 82.8Z" fill="#15121F" stroke="#15121F" stroke-width="3"/>
<path d="M31.7 83.8L54.1 70" stroke="#15121F" stroke-width="17"/>
<path d="M26.8 83.8L20.2 98M33.4 87.5L27.6 102.3" stroke="#3B3550" stroke-width="1.6"/>
<circle cx="63.14" cy="60.9" r="10.5" fill="#15121F" stroke="#111111" stroke-width="1.5"/>
<ellipse cx="63.14" cy="61.9" rx="7.5" ry="7.8" fill="#ffffff" stroke="#111111" stroke-width="1.3"/>
<circle cx="60.34" cy="60.7" r="2.2" fill="#111111"/>
<circle cx="65.94" cy="60.7" r="2.2" fill="#111111"/>
<path d="M63.14 62.9l-1.2 2h2.4Z" fill="#111111"/>
<path d="M59.64 66.9h7M61.64 65.8v2.2M64.64 65.8v2.2" stroke="#111111" stroke-width="0.9"/>
<path d="M26.8 44.8L26.5 42.4L25.8 40.4L24.6 38.9L23 38L21.2 37.8L19.1 38.1L16.9 39.1L14.7 40.7L12.6 42.7L10.7 45.1L9.1 47.8L7.9 50.7L7.2 53.5L6.9 56.2L7.2 58.6L7.9 60.6L9.1 62.1L10.7 63L12.6 63.2L14.7 62.9L16.9 61.9L19.1 60.3L21.2 58.3L23 55.9L24.6 53.2L25.8 50.3L26.5 47.5Z" fill="#111111" stroke="#111111" stroke-width="1.6"/>
<path d="M27.9 45.4L27.6 43L26.9 41L25.7 39.6L24.1 38.7L22.2 38.4L20.1 38.7L17.9 39.7L15.7 41.3L13.6 43.3L11.7 45.8L10.2 48.5L9 51.3L8.3 54.1L8 56.8L8.3 59.2L9 61.2L10.2 62.7L11.7 63.6L13.6 63.9L15.7 63.5L17.9 62.5L20.1 61L22.2 58.9L24.1 56.5L25.7 53.8L26.9 50.9L27.6 48.1Z" fill="#111111" stroke="#111111" stroke-width="1.6"/>
<path d="M28.9 46L28.7 43.6L27.9 41.7L26.8 40.2L25.2 39.3L23.3 39L21.2 39.4L19 40.3L16.8 41.9L14.7 43.9L12.8 46.4L11.3 49.1L10.1 51.9L9.3 54.8L9.1 57.4L9.3 59.8L10.1 61.8L11.3 63.3L12.8 64.2L14.7 64.5L16.8 64.1L19 63.1L21.2 61.6L23.3 59.5L25.2 57.1L26.8 54.4L27.9 51.5L28.7 48.7Z" fill="#111111" stroke="#111111" stroke-width="1.6"/>
<path d="M30 46.7L29.8 44.3L29 42.3L27.8 40.8L26.3 39.9L24.4 39.6L22.3 40L20.1 41L17.9 42.5L15.8 44.6L13.9 47L12.3 49.7L11.1 52.5L10.4 55.4L10.2 58.1L10.4 60.4L11.1 62.4L12.3 63.9L13.9 64.8L15.8 65.1L17.9 64.7L20.1 63.8L22.3 62.2L24.4 60.2L26.3 57.7L27.8 55L29 52.2L29.8 49.3Z" fill="#111111" stroke="#111111" stroke-width="1.6"/>
<path d="M26.8 44.8L26.5 42.4L25.8 40.4L24.6 38.9L23 38L21.2 37.8L19.1 38.1L16.9 39.1L14.7 40.7L12.6 42.7L10.7 45.1L9.1 47.8L7.9 50.7L7.2 53.5L6.9 56.2L7.2 58.6L7.9 60.6L9.1 62.1L10.7 63L12.6 63.2L14.7 62.9L16.9 61.9L19.1 60.3L21.2 58.3L23 55.9L24.6 53.2L25.8 50.3L26.5 47.5Z" stroke="#111111" stroke-width="1.6"/>
<path d="M30.9 47.2L30.7 44.8L29.9 42.8L28.7 41.3L27.2 40.4L25.3 40.1L23.2 40.5L21 41.5L18.8 43L16.7 45.1L14.8 47.5L13.2 50.2L12.1 53.1L11.3 55.9L11.1 58.6L11.3 61L12.1 63L13.2 64.4L14.8 65.3L16.7 65.6L18.8 65.3L21 64.3L23.2 62.7L25.3 60.7L27.2 58.2L28.7 55.5L29.9 52.7L30.7 49.9Z" fill="#3A3A3A" stroke="#111111" stroke-width="1.6"/>
<path d="M27.1 49.3L27 47.9L26.5 46.6L25.8 45.7L24.8 45.1L23.7 45L22.4 45.2L21 45.8L19.6 46.8L18.3 48L17.2 49.6L16.2 51.2L15.5 53L15 54.7L14.8 56.4L15 57.9L15.5 59.1L16.2 60L17.2 60.6L18.3 60.8L19.6 60.6L21 59.9L22.4 59L23.7 57.7L24.8 56.2L25.8 54.5L26.5 52.8L27 51Z" fill="#3A3A3A" stroke="#111111" stroke-width="1.3"/>
<path d="M23 51.7L22.9 51.3L22.8 50.9L22.5 50.6L22.2 50.4L21.9 50.3L21.4 50.4L21 50.6L20.5 50.9L20.1 51.3L19.8 51.8L19.4 52.3L19.2 52.9L19.1 53.5L19 54L19.1 54.5L19.2 54.9L19.4 55.2L19.8 55.4L20.1 55.4L20.5 55.4L21 55.2L21.4 54.8L21.9 54.4L22.2 53.9L22.5 53.4L22.8 52.8L22.9 52.3Z" fill="#BDBDBD" stroke="#111111" stroke-width="1"/>
<path d="M21 52.9L66.4 79" stroke="#111111" stroke-width="4.2"/>
<path d="M21 52.9L66.4 79" stroke="#BDBDBD" stroke-width="2.4"/>
<path d="M44.8 68.5L33.8 70.7" stroke="#15121F" stroke-width="7.5"/>
<path d="M33.8 69.7L34.1 61.4" stroke="#ffffff" stroke-width="3"/>
<path d="M32 59.2L36.2 61.6" stroke="#ffffff" stroke-width="4.5"/>
<path d="M56.7 75.3L56.1 83.5" stroke="#15121F" stroke-width="7.5"/>
<path d="M56.1 82.6L54.2 72.9" stroke="#ffffff" stroke-width="3"/>
<path d="M52.1 70.8L56.2 73.1" stroke="#ffffff" stroke-width="4.5"/>
<path d="M77.2 73.8L76.9 71.4L76.2 69.4L75 67.9L73.5 67L71.6 66.7L69.5 67.1L67.3 68.1L65.1 69.6L63 71.7L61.1 74.1L59.5 76.8L58.3 79.7L57.6 82.5L57.4 85.2L57.6 87.6L58.3 89.6L59.5 91L61.1 91.9L63 92.2L65.1 91.9L67.3 90.9L69.5 89.3L71.6 87.3L73.5 84.8L75 82.1L76.2 79.3L76.9 76.5Z" fill="#111111" stroke="#111111" stroke-width="1.6"/>
<path d="M78.3 74.4L78 72L77.3 70L76.1 68.5L74.5 67.6L72.7 67.3L70.6 67.7L68.3 68.7L66.1 70.2L64 72.3L62.2 74.7L60.6 77.4L59.4 80.3L58.7 83.1L58.4 85.8L58.7 88.2L59.4 90.2L60.6 91.7L62.2 92.6L64 92.8L66.1 92.5L68.3 91.5L70.6 89.9L72.7 87.9L74.5 85.5L76.1 82.7L77.3 79.9L78 77.1Z" fill="#111111" stroke="#111111" stroke-width="1.6"/>
<path d="M79.3 75L79.1 72.6L78.4 70.6L77.2 69.1L75.6 68.2L73.7 68L71.6 68.3L69.4 69.3L67.2 70.9L65.1 72.9L63.2 75.4L61.7 78.1L60.5 80.9L59.8 83.7L59.5 86.4L59.8 88.8L60.5 90.8L61.7 92.3L63.2 93.2L65.1 93.5L67.2 93.1L69.4 92.1L71.6 90.6L73.7 88.5L75.6 86.1L77.2 83.4L78.4 80.5L79.1 77.7Z" fill="#111111" stroke="#111111" stroke-width="1.6"/>
<path d="M80.4 75.6L80.2 73.2L79.4 71.2L78.3 69.8L76.7 68.9L74.8 68.6L72.7 68.9L70.5 69.9L68.3 71.5L66.2 73.5L64.3 76L62.7 78.7L61.6 81.5L60.8 84.3L60.6 87L60.8 89.4L61.6 91.4L62.7 92.9L64.3 93.8L66.2 94.1L68.3 93.7L70.5 92.7L72.7 91.2L74.8 89.1L76.7 86.7L78.3 84L79.4 81.1L80.2 78.3Z" fill="#111111" stroke="#111111" stroke-width="1.6"/>
<path d="M77.2 73.8L76.9 71.4L76.2 69.4L75 67.9L73.5 67L71.6 66.7L69.5 67.1L67.3 68.1L65.1 69.6L63 71.7L61.1 74.1L59.5 76.8L58.3 79.7L57.6 82.5L57.4 85.2L57.6 87.6L58.3 89.6L59.5 91L61.1 91.9L63 92.2L65.1 91.9L67.3 90.9L69.5 89.3L71.6 87.3L73.5 84.8L75 82.1L76.2 79.3L76.9 76.5Z" stroke="#111111" stroke-width="1.6"/>
<path d="M81.3 76.2L81.1 73.8L80.3 71.8L79.2 70.3L77.6 69.4L75.7 69.1L73.6 69.5L71.4 70.5L69.2 72L67.1 74.1L65.2 76.5L63.7 79.2L62.5 82L61.7 84.9L61.5 87.5L61.7 89.9L62.5 91.9L63.7 93.4L65.2 94.3L67.1 94.6L69.2 94.2L71.4 93.3L73.6 91.7L75.7 89.6L77.6 87.2L79.2 84.5L80.3 81.7L81.1 78.8Z" fill="#3A3A3A" stroke="#111111" stroke-width="1.6"/>
<path d="M77.6 78.3L77.4 76.8L76.9 75.6L76.2 74.7L75.2 74.1L74.1 73.9L72.8 74.2L71.4 74.8L70 75.7L68.7 77L67.6 78.5L66.6 80.2L65.9 82L65.4 83.7L65.3 85.4L65.4 86.9L65.9 88.1L66.6 89L67.6 89.6L68.7 89.8L70 89.5L71.4 88.9L72.8 88L74.1 86.7L75.2 85.2L76.2 83.5L76.9 81.7L77.4 80Z" fill="#3A3A3A" stroke="#111111" stroke-width="1.3"/>
<path d="M73.4 80.7L73.3 80.2L73.2 79.8L73 79.5L72.6 79.4L72.3 79.3L71.8 79.4L71.4 79.6L71 79.9L70.5 80.3L70.2 80.8L69.9 81.3L69.6 81.9L69.5 82.5L69.4 83L69.5 83.5L69.6 83.9L69.9 84.2L70.2 84.3L70.5 84.4L71 84.3L71.4 84.1L71.8 83.8L72.3 83.4L72.6 82.9L73 82.4L73.2 81.8L73.3 81.2Z" fill="#BDBDBD" stroke="#111111" stroke-width="1"/>
''',
  'no_llms_allowed': '''
<circle cx="50" cy="50" r="47" fill="#9ED3F0"/>
<path d="M50 24V14" stroke="#111111" stroke-width="3"/>
<circle cx="50" cy="13" r="4" fill="#FF6A1F" stroke="#111111" stroke-width="1.6"/>
<rect x="15" y="40" width="8" height="18" rx="3" fill="#8C8C86" stroke="#111111" stroke-width="2"/>
<rect x="77" y="40" width="8" height="18" rx="3" fill="#8C8C86" stroke="#111111" stroke-width="2"/>
<rect x="22" y="23" width="56" height="51" rx="9" fill="#BDBDBD" stroke="#111111" stroke-width="2.4"/>
<circle cx="36" cy="40" r="7" fill="#ffffff" stroke="#111111" stroke-width="2"/>
<circle cx="64" cy="40" r="7" fill="#ffffff" stroke="#111111" stroke-width="2"/>
<circle cx="37" cy="42" r="3" fill="#111111"/>
<circle cx="63" cy="42" r="3" fill="#111111"/>
<path d="M28 31L42 35M72 31L58 35" stroke="#111111" stroke-width="2.4"/>
<rect x="36" y="62" width="28" height="7" rx="2" fill="#111111"/>
<path d="M41 62V69M46 62V69M51 62V69M56 62V69M60 62V69" stroke="#BDBDBD" stroke-width="1.4"/>
<path d="M36 74H64V81H36Z" fill="#8C8C86" stroke="#111111" stroke-width="2"/>
<path d="M18 97Q20 81 36 81H64Q80 81 82 97Z" fill="#BDBDBD" stroke="#111111" stroke-width="2.4"/>
<path d="M19 19L81 81" stroke="#C8281E" stroke-width="7"/>
<circle cx="50" cy="50" r="43" stroke="#C8281E" stroke-width="7"/>
''',
  'clout': '''
<circle cx="50" cy="50" r="47" fill="#D94F8C"/>
<circle cx="50" cy="46" r="37" stroke="#111111" stroke-width="10"/>
<circle cx="50" cy="46" r="37" stroke="#ffffff" stroke-width="7"/>
<path d="M22 98Q24 77 42 75H58Q76 77 78 98Z" fill="#23E0E0" stroke="#111111" stroke-width="2.4"/>
<path d="M43 68H57V77Q50 83 43 77Z" fill="#E8A23A" stroke="#111111" stroke-width="2"/>
<circle cx="50" cy="48" r="23" fill="#FFC83D" stroke="#111111" stroke-width="2.4"/>
<path d="M27 45Q28 23 50 23Q72 23 73 45Q63 40 60 31Q48 41 27 45Z" fill="#8A5426" stroke="#111111" stroke-width="2"/>
<rect x="31" y="41" width="16" height="9" rx="4" fill="#111111"/>
<rect x="53" y="41" width="16" height="9" rx="4" fill="#111111"/>
<path d="M46 44H54M30 45L27 43M70 45L73 43" stroke="#111111" stroke-width="2.4"/>
<path d="M34 44L39 43M56 44L61 43" stroke="#9ED3F0" stroke-width="1.8"/>
<path d="M43 62Q50 57 57 62Q50 69 43 62Z" fill="#C8281E" stroke="#111111" stroke-width="1.4"/>
<path d="M72 97Q88 92 84 76" stroke="#23E0E0" stroke-width="9"/>
<circle cx="84" cy="73" r="5.5" fill="#FFC83D" stroke="#111111" stroke-width="1.6"/>
<rect x="75" y="48" width="17" height="27" rx="3" fill="#111111"/>
<circle cx="80" cy="53.5" r="2" fill="#9ED3F0"/>
<rect x="7" y="58" width="27" height="17" rx="5" fill="#C8281E" stroke="#111111" stroke-width="2"/>
<path d="M17 74L20 82L25 74Z" fill="#C8281E"/>
<path d="M20.5 71Q12 66 14 63Q17 60 20.5 64Q24 60 27 63Q29 66 20.5 71Z" fill="#ffffff"/>
''',
};
