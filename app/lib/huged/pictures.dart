/// 2026 Huged's drawings: the things people's year of lifting came to, and
/// who is under them, in the little of SVG that [Drawing] reads. A thing
/// lies within 0–342 across and rests on 128 down, on the hands of
/// [hugedArms]; the most any reaches up is -100.
library;

const hugedArms = '''
<path d="M150 214L132 172L128 133M178 214L196 172L200 133" stroke="#FFC83D" stroke-width="11"/>
''';

const hugedLifter = '''
<path d="M156 270L142 304V330M172 270L186 304V330" stroke="#24407F" stroke-width="14"/>
<path d="M136 334H146M182 334H194" stroke="#111111" stroke-width="10"/>
<path d="M164 220V268" stroke="#C8281E" stroke-width="32"/>
<g transform="translate(164 190) scale(2.5)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy=".2" r="1" fill="#111111"/>
<circle cx="2.7" cy=".2" r="1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.2"/>
</g>
''';

const hugedLifterOnDark = '''
<path d="M156 270L142 304V330M172 270L186 304V330" stroke="#ffffff" stroke-width="14"/>
<path d="M136 334H146M182 334H194" stroke="#C8281E" stroke-width="10"/>
<path d="M164 220V268" stroke="#C8281E" stroke-width="32"/>
<g transform="translate(164 190) scale(2.5)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy=".2" r="1" fill="#111111"/>
<circle cx="2.7" cy=".2" r="1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.2"/>
</g>
''';

const hugedLifterOnOrange = '''
<path d="M156 270L142 304V330M172 270L186 304V330" stroke="#24407F" stroke-width="14"/>
<path d="M136 334H146M182 334H194" stroke="#111111" stroke-width="10"/>
<path d="M164 220V268" stroke="#ffffff" stroke-width="32"/>
<g transform="translate(164 190) scale(2.5)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy=".2" r="1" fill="#111111"/>
<circle cx="2.7" cy=".2" r="1" fill="#111111"/>
<path d="M-3 4.5L-1.5 3L0 4.5L1.5 3L3 4.5" stroke="#111111" stroke-width="1.2"/>
</g>
''';

const hugedYapper = '''
<path d="M40 10H292Q312 10 312 30V122Q312 142 292 142H112L70 178L78 142H40Q20 142 20 122V30Q20 10 40 10Z" fill="#ffffff" stroke="#111111" stroke-width="4"/>
<text x="44" y="62" font-size="30" fill="#111111">yap yap yap</text>
<text x="44" y="94" font-size="24" fill="#111111">yap yap yap yap</text>
<text x="44" y="122" font-size="18" fill="#111111">yap yap yap yap yap yap</text>
<g transform="translate(52 226) scale(5)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy=".2" r="1" fill="#111111"/>
<circle cx="2.7" cy=".2" r="1" fill="#111111"/>
<path d="M-3.4 2.6Q0 9.5 3.4 2.6Z" stroke="#111111" stroke-width="1.2"/>
</g>
''';

const hugedOneBro = '''
<path d="M157 236V300M185 236V300" stroke="#111111" stroke-width="16"/>
<path d="M171 158V222" stroke="#FF4F00" stroke-width="54"/>
<g transform="translate(171 86) scale(4.3)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy=".2" r="1" fill="#111111"/>
<circle cx="2.7" cy=".2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<rect x="0" y="176" width="342" height="8" rx="3" fill="#BDBDBD"/>
<rect x="8" y="136" width="14" height="88" rx="4" fill="#111111"/>
<rect x="26" y="136" width="14" height="88" rx="4" fill="#111111"/>
<rect x="302" y="136" width="14" height="88" rx="4" fill="#111111"/>
<rect x="320" y="136" width="14" height="88" rx="4" fill="#111111"/>
<path d="M147 150L137 180M195 150L207 180" stroke="#FFC83D" stroke-width="13"/>
''';

const hugedTwoBros = '''
<path d="M72 236V300M100 236V300" stroke="#111111" stroke-width="16"/>
<path d="M86 158V222" stroke="#FF4F00" stroke-width="54"/>
<g transform="translate(86 86) scale(4.3)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy=".2" r="1" fill="#111111"/>
<circle cx="2.7" cy=".2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<path d="M242 236V300M270 236V300" stroke="#111111" stroke-width="16"/>
<path d="M256 158V222" stroke="#2FB08C" stroke-width="54"/>
<g transform="translate(256 86) scale(4.3)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#3C5FB0"/>
<circle cx="-2.7" cy=".2" r="1" fill="#111111"/>
<circle cx="2.7" cy=".2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<rect x="0" y="176" width="342" height="8" rx="3" fill="#BDBDBD"/>
<rect x="8" y="136" width="14" height="88" rx="4" fill="#111111"/>
<rect x="26" y="136" width="14" height="88" rx="4" fill="#111111"/>
<rect x="302" y="136" width="14" height="88" rx="4" fill="#111111"/>
<rect x="320" y="136" width="14" height="88" rx="4" fill="#111111"/>
<path d="M62 150L52 180M110 150L122 180" stroke="#FFC83D" stroke-width="13"/>
<path d="M232 150L222 180M280 150L292 180" stroke="#FFC83D" stroke-width="13"/>
''';

const hugedThings = <String, String>{
  'piano': '''
<path d="M54 40L250 -78Q292 -70 288 -30L276 40Z" fill="#111111" stroke="#111111" stroke-width="3"/>
<path d="M210 40L226 -30" stroke="#BDBDBD" stroke-width="3"/>
<rect x="34" y="40" width="268" height="36" rx="6" fill="#24242A" stroke="#111111" stroke-width="3"/>
<rect x="26" y="62" width="120" height="16" rx="2" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M38 62V78" stroke="#111111" stroke-width="3"/>
<path d="M50 62V78" stroke="#111111" stroke-width="3"/>
<path d="M62 62V78" stroke="#111111" stroke-width="3"/>
<path d="M74 62V78" stroke="#111111" stroke-width="3"/>
<path d="M86 62V78" stroke="#111111" stroke-width="3"/>
<path d="M98 62V78" stroke="#111111" stroke-width="3"/>
<path d="M110 62V78" stroke="#111111" stroke-width="3"/>
<path d="M122 62V78" stroke="#111111" stroke-width="3"/>
<path d="M134 62V78" stroke="#111111" stroke-width="3"/>
<rect x="35" y="62" width="6" height="9" rx="1" fill="#111111" stroke="#111111" stroke-width="3"/>
<rect x="47" y="62" width="6" height="9" rx="1" fill="#111111" stroke="#111111" stroke-width="3"/>
<rect x="71" y="62" width="6" height="9" rx="1" fill="#111111" stroke="#111111" stroke-width="3"/>
<rect x="83" y="62" width="6" height="9" rx="1" fill="#111111" stroke="#111111" stroke-width="3"/>
<rect x="95" y="62" width="6" height="9" rx="1" fill="#111111" stroke="#111111" stroke-width="3"/>
<rect x="119" y="62" width="6" height="9" rx="1" fill="#111111" stroke="#111111" stroke-width="3"/>
<rect x="131" y="62" width="6" height="9" rx="1" fill="#111111" stroke="#111111" stroke-width="3"/>
<rect x="60" y="78" width="14" height="44" rx="2" fill="#111111" stroke="#111111" stroke-width="3"/>
<rect x="268" y="78" width="14" height="44" rx="2" fill="#111111" stroke="#111111" stroke-width="3"/>
<rect x="168" y="78" width="14" height="44" rx="2" fill="#111111" stroke="#111111" stroke-width="3"/>
<circle cx="67" cy="122" r="5" fill="#FFC83D" stroke="#111111" stroke-width="3"/>
<circle cx="275" cy="122" r="5" fill="#FFC83D" stroke="#111111" stroke-width="3"/>
<circle cx="175" cy="122" r="5" fill="#FFC83D" stroke="#111111" stroke-width="3"/>
''',
  'cow': '''
<path d="M84 126V84H102V126ZM118 126V84H134V126ZM206 126V84H222V126ZM236 126V84H254V126Z" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M262 34Q286 50 276 92" stroke="#111111" stroke-width="3"/>
<circle cx="276" cy="96" r="6" fill="#111111" stroke="#111111" stroke-width="3"/>
<rect x="78" y="24" width="188" height="76" rx="30" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M124 25H168Q172 56 146 58Q120 54 124 25ZM206 99Q204 72 232 68Q258 70 252 98Z" fill="#111111" stroke="#111111" stroke-width="3"/>
<path d="M172 100H206Q206 114 189 114Q172 114 172 100Z" fill="#EE86B4" stroke="#111111" stroke-width="3"/>
<path d="M48 -4Q40 -22 52 -26M94 -4Q102 -22 90 -26" stroke="#111111" stroke-width="3"/>
<path d="M44 6L22 4L38 20ZM98 6L120 4L104 20Z" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<rect x="42" y="-6" width="58" height="66" rx="22" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<rect x="38" y="34" width="66" height="32" rx="15" fill="#EE86B4" stroke="#111111" stroke-width="3"/>
<circle cx="60" cy="18" r="3.3800000000000003" fill="#111111"/>
<circle cx="83.4" cy="18" r="3.3800000000000003" fill="#111111"/>
<circle cx="58" cy="50" r="2" fill="#111111" stroke="#111111" stroke-width="3"/>
<circle cx="84" cy="50" r="2" fill="#111111" stroke="#111111" stroke-width="3"/>
''',
  'hotTub': '''
<g transform="translate(58 26) scale(2.4)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy=".2" r="1" fill="#111111"/>
<circle cx="2.7" cy=".2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<g transform="translate(103 32) scale(2.4)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#3C5FB0"/>
<circle cx="-2.7" cy=".2" r="1" fill="#111111"/>
<circle cx="2.7" cy=".2" r="1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.2"/>
</g>
<g transform="translate(148 26) scale(2.4)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#FF4F00"/>
<circle cx="-2.7" cy=".2" r="1" fill="#111111"/>
<circle cx="2.7" cy=".2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<g transform="translate(193 32) scale(2.4)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#5B2DB8"/>
<circle cx="-2.7" cy=".2" r="1" fill="#111111"/>
<circle cx="2.7" cy=".2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<g transform="translate(238 26) scale(2.4)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#C8281E"/>
<circle cx="-2.7" cy=".2" r="1" fill="#111111"/>
<circle cx="2.7" cy=".2" r="1" fill="#111111"/>
<path d="M-2.5 4H2.5" stroke="#111111" stroke-width="1.2"/>
</g>
<g transform="translate(283 32) scale(2.4)">
<circle cx="0" cy="0" r="8" fill="#FFC83D"/>
<rect x="-8" y="-5.6" width="16" height="3.4" rx="1" fill="#3C5FB0"/>
<circle cx="-2.7" cy=".2" r="1" fill="#111111"/>
<circle cx="2.7" cy=".2" r="1" fill="#111111"/>
<path d="M-3 3Q0 6.5 3 3" stroke="#111111" stroke-width="1.2"/>
</g>
<path d="M22 52Q36 44 50 52Q64 60 78 52Q92 44 106 52Q120 60 134 52Q148 44 162 52Q176 60 190 52Q204 44 218 52Q232 60 246 52Q260 44 274 52Q288 60 302 52Q316 44 320 52V74H22Z" fill="#9ED3F0" stroke="#111111" stroke-width="3"/>
<path d="M12 62H330L316 126H26Z" fill="#A8512A" stroke="#111111" stroke-width="3"/>
<path d="M52 64V124" stroke="#111111" stroke-width="3"/>
<path d="M86 64V124" stroke="#111111" stroke-width="3"/>
<path d="M120 64V124" stroke="#111111" stroke-width="3"/>
<path d="M154 64V124" stroke="#111111" stroke-width="3"/>
<path d="M188 64V124" stroke="#111111" stroke-width="3"/>
<path d="M222 64V124" stroke="#111111" stroke-width="3"/>
<path d="M256 64V124" stroke="#111111" stroke-width="3"/>
<path d="M290 64V124" stroke="#111111" stroke-width="3"/>
<rect x="6" y="56" width="330" height="13" rx="5" fill="#C98B4A" stroke="#111111" stroke-width="3"/>
<path d="M90 -8Q80 -20 90 -32Q100 -44 90 -56M170 -12Q160 -24 170 -36Q180 -48 170 -60M252 -8Q242 -20 252 -32Q262 -44 252 -56" stroke="#ffffff" stroke-width="5"/>
''',
  'elephant': '''
<g transform="translate(36 0)">
<path d="M66 126V96H94V126ZM204 126V96H232V126Z" fill="#7C8794" stroke="#111111" stroke-width="3"/>
<path d="M58 60Q58 10 120 6H196Q250 10 250 66V106H60Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M100 104V126H130V104M170 104V126H200V104" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M249 42L268 66" stroke="#111111" stroke-width="3"/>
<path d="M84 0Q38 -16 24 24Q16 60 24 92Q26 106 12 102L8 114Q40 122 42 92L46 70Q80 72 92 48Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M84 2Q122 -6 122 30Q118 64 90 60Q76 34 84 2Z" fill="#C9A7B0" stroke="#111111" stroke-width="3"/>
<path d="M44 72Q36 88 22 84Q30 78 32 68Z" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="50" cy="28" r="3.12" fill="#111111"/>
<circle cx="50.0" cy="28" r="3.12" fill="#111111"/>
</g>
''',
  'fishFinger': '''
<path d="M16 40L44 8H330L308 40Z" fill="#F2B84B" stroke="#111111" stroke-width="3"/>
<path d="M308 40L330 8V92L308 126Z" fill="#C98326" stroke="#111111" stroke-width="3"/>
<rect x="14" y="40" width="294" height="86" rx="8" fill="#E8A033" stroke="#111111" stroke-width="3"/>
<path d="M34 58h8" stroke="#A8651A" stroke-width="4"/>
<path d="M66 52h4" stroke="#A8651A" stroke-width="4"/>
<path d="M98 64h10" stroke="#A8651A" stroke-width="4"/>
<path d="M250 56h8" stroke="#A8651A" stroke-width="4"/>
<path d="M282 72h6" stroke="#A8651A" stroke-width="4"/>
<path d="M40 96h6" stroke="#A8651A" stroke-width="4"/>
<path d="M74 112h10" stroke="#A8651A" stroke-width="4"/>
<path d="M110 104h4" stroke="#A8651A" stroke-width="4"/>
<path d="M236 110h8" stroke="#A8651A" stroke-width="4"/>
<path d="M276 100h10" stroke="#A8651A" stroke-width="4"/>
<path d="M60 78h5" stroke="#A8651A" stroke-width="4"/>
<path d="M220 72h4" stroke="#A8651A" stroke-width="4"/>
<path d="M292 116h3" stroke="#A8651A" stroke-width="4"/>
<path d="M60 22h8" stroke="#A8651A" stroke-width="4"/>
<path d="M120 28h6" stroke="#A8651A" stroke-width="4"/>
<path d="M190 18h9" stroke="#A8651A" stroke-width="4"/>
<path d="M262 26h6" stroke="#A8651A" stroke-width="4"/>
<circle cx="150" cy="74" r="4.16" fill="#111111"/>
<circle cx="178.8" cy="74" r="4.16" fill="#111111"/>
<path d="M154 92Q164 102 176 92" stroke="#111111" stroke-width="3"/>
''',
  'moai': '''
<path d="M118 126L112 40L104 -28Q104 -86 168 -88Q234 -86 234 -28L226 40L222 126Z" fill="#8C8C86" stroke="#111111" stroke-width="3"/>
<path d="M106 -30Q138 -44 162 -28L156 34Q168 48 182 34L176 -28Q200 -44 232 -30L230 -14Q206 -24 192 -8M108 -14Q132 -24 148 -8" fill="#A3A39C" stroke="#111111" stroke-width="3"/>
<path d="M118 -10H146L142 4H120ZM192 -10H222L220 4H196Z" fill="#4A4A44" stroke="#111111" stroke-width="3"/>
<path d="M136 66Q168 54 202 66Q168 80 136 66Z" fill="#6E6E68" stroke="#111111" stroke-width="3"/>
<path d="M104 -20Q90 -14 96 40L110 44M234 -20Q248 -14 242 40L228 44" fill="#8C8C86" stroke="#111111" stroke-width="3"/>
<path d="M128 96Q168 112 212 96" stroke="#111111" stroke-width="3"/>
''',
  'stonehenge': '''
<path d="M20 116L12 62Q14 40 40 38L150 28L290 36Q326 40 330 66L322 118Q300 128 170 126Q40 128 20 116Z" fill="#9E9E98" stroke="#111111" stroke-width="3"/>
<path d="M42 38L58 60L46 92M210 32L198 58L222 84M290 38L282 66" stroke="#111111" stroke-width="3"/>
<path d="M12 62Q60 74 58 60" stroke="#111111" stroke-width="3"/>
<circle cx="92" cy="98" r="6" fill="#3D8B4A"/>
<circle cx="104" cy="104" r="9" fill="#3D8B4A"/>
<circle cx="120" cy="100" r="5" fill="#3D8B4A"/>
<circle cx="262" cy="102" r="8" fill="#3D8B4A"/>
<circle cx="276" cy="96" r="5" fill="#3D8B4A"/>
<path d="M140 34Q140 14 162 16Q178 18 178 32Z" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M176 18L192 22L176 26Z" fill="#FF4F00" stroke="#111111" stroke-width="3"/>
<circle cx="169" cy="14" r="9" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="171" cy="13" r="1.4" fill="#111111" stroke="#111111" stroke-width="3"/>
''',
  'truck': '''
<rect x="6" y="-22" width="226" height="116" rx="6" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<text x="119" y="50" font-size="40" text-anchor="middle" fill="#111111">HEAVY</text>
<path d="M240 100V8Q240 0 248 0H288Q296 0 300 8L314 48H328Q336 50 336 60V100Z" fill="#3C5FB0" stroke="#111111" stroke-width="3"/>
<path d="M262 10H286L300 48H262Z" fill="#9ED3F0" stroke="#111111" stroke-width="3"/>
<path d="M246 0V-24" stroke="#111111" stroke-width="3"/>
<rect x="6" y="92" width="326" height="12" rx="2" fill="#616161" stroke="#111111" stroke-width="3"/>
<circle cx="34" cy="110" r="16" fill="#111111" stroke="#111111" stroke-width="3"/>
<circle cx="34" cy="110" r="6.72" fill="#BDBDBD" stroke="#111111" stroke-width="3"/>
<circle cx="70" cy="110" r="16" fill="#111111" stroke="#111111" stroke-width="3"/>
<circle cx="70" cy="110" r="6.72" fill="#BDBDBD" stroke="#111111" stroke-width="3"/>
<circle cx="206" cy="110" r="16" fill="#111111" stroke="#111111" stroke-width="3"/>
<circle cx="206" cy="110" r="6.72" fill="#BDBDBD" stroke="#111111" stroke-width="3"/>
<circle cx="250" cy="110" r="16" fill="#111111" stroke="#111111" stroke-width="3"/>
<circle cx="250" cy="110" r="6.72" fill="#BDBDBD" stroke="#111111" stroke-width="3"/>
<circle cx="310" cy="110" r="16" fill="#111111" stroke="#111111" stroke-width="3"/>
<circle cx="310" cy="110" r="6.72" fill="#BDBDBD" stroke="#111111" stroke-width="3"/>
''',
  'shuttle': '''
<path d="M250 40L294 -50H318L312 40Z" fill="#ffffff" stroke="#ffffff" stroke-width="3"/>
<path d="M16 88Q30 42 88 34H300Q316 36 316 60V100H40Q16 100 16 88Z" fill="#ffffff" stroke="#ffffff" stroke-width="3"/>
<path d="M17 90Q60 84 120 88L214 72L318 104V112H40Q18 106 17 90Z" fill="#4A4A44" stroke="#111111" stroke-width="3"/>
<path d="M58 52L84 42V54L54 62Z" fill="#111111" stroke="#111111" stroke-width="3"/>
<path d="M122 36V72M250 36V72" stroke="#111111" stroke-width="3"/>
<path d="M318 44L336 38V62L318 60ZM318 74L336 70V94L318 90Z" fill="#9E9E9E" stroke="#111111" stroke-width="3"/>
<rect x="150" y="46" width="70" height="16" rx="2" fill="#C8281E" stroke="#111111" stroke-width="3"/>
''',
  'blueWhale': '''
<path d="M12 60Q14 6 96 0Q190 -6 262 44Q290 60 306 24Q286 14 284 -10Q306 -6 316 8Q324 -8 342 -12Q342 14 326 26Q322 84 262 108Q200 128 110 126Q14 124 12 60Z" fill="#3C5FB0" stroke="#111111" stroke-width="3"/>
<path d="M12 66Q80 84 150 74Q160 110 120 126Q16 126 12 66Z" fill="#DBE7F5" stroke="#111111" stroke-width="3"/>
<path d="M34 84Q80 98 142 90M46 102Q88 112 132 106" stroke="#111111" stroke-width="3"/>
<path d="M168 96Q180 124 214 122Q206 98 196 88Z" fill="#2C4A92" stroke="#111111" stroke-width="3"/>
<circle cx="118" cy="48" r="4" fill="#111111" stroke="#111111" stroke-width="3"/>
<path d="M100 -12V-40Q100 -56 82 -54M100 -40Q100 -58 120 -54" stroke="#ffffff" stroke-width="6"/>
''',
  'spaceStation': '''
<rect x="4" y="-40" width="34" height="64" rx="2" fill="#FFC83D" stroke="#111111" stroke-width="3"/>
<path d="M21 -40V24M4 -19H38M4 3H38" stroke="#111111" stroke-width="3"/>
<rect x="4" y="48" width="34" height="64" rx="2" fill="#FFC83D" stroke="#111111" stroke-width="3"/>
<path d="M21 48V112M4 69H38M4 91H38" stroke="#111111" stroke-width="3"/>
<rect x="44" y="-40" width="34" height="64" rx="2" fill="#FFC83D" stroke="#111111" stroke-width="3"/>
<path d="M61 -40V24M44 -19H78M44 3H78" stroke="#111111" stroke-width="3"/>
<rect x="44" y="48" width="34" height="64" rx="2" fill="#FFC83D" stroke="#111111" stroke-width="3"/>
<path d="M61 48V112M44 69H78M44 91H78" stroke="#111111" stroke-width="3"/>
<rect x="264" y="-40" width="34" height="64" rx="2" fill="#FFC83D" stroke="#111111" stroke-width="3"/>
<path d="M281 -40V24M264 -19H298M264 3H298" stroke="#111111" stroke-width="3"/>
<rect x="264" y="48" width="34" height="64" rx="2" fill="#FFC83D" stroke="#111111" stroke-width="3"/>
<path d="M281 48V112M264 69H298M264 91H298" stroke="#111111" stroke-width="3"/>
<rect x="304" y="-40" width="34" height="64" rx="2" fill="#FFC83D" stroke="#111111" stroke-width="3"/>
<path d="M321 -40V24M304 -19H338M304 3H338" stroke="#111111" stroke-width="3"/>
<rect x="304" y="48" width="34" height="64" rx="2" fill="#FFC83D" stroke="#111111" stroke-width="3"/>
<path d="M321 48V112M304 69H338M304 91H338" stroke="#111111" stroke-width="3"/>
<rect x="4" y="30" width="334" height="12" rx="2" fill="#BDBDBD" stroke="#111111" stroke-width="3"/>
<rect x="150" y="-26" width="42" height="150" rx="16" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<rect x="106" y="54" width="130" height="34" rx="14" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M150 6H192M150 100H192M132 54V88M210 54V88" stroke="#111111" stroke-width="3"/>
<circle cx="171" cy="-4" r="9" fill="#9ED3F0" stroke="#111111" stroke-width="3"/>
<circle cx="171" cy="71" r="10" fill="#9ED3F0" stroke="#111111" stroke-width="3"/>
''',
  'hundredElephants': '''
<rect x="4" y="122" width="334" height="7" rx="2" fill="#8A5426" stroke="#111111" stroke-width="3"/>
<g transform="translate(11 92) scale(.275)">
<path d="M66 126V96H94V126ZM204 126V96H232V126Z" fill="#7C8794" stroke="#111111" stroke-width="3"/>
<path d="M58 60Q58 10 120 6H196Q250 10 250 66V106H60Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M100 104V126H130V104M170 104V126H200V104" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M249 42L268 66" stroke="#111111" stroke-width="3"/>
<path d="M84 0Q38 -16 24 24Q16 60 24 92Q26 106 12 102L8 114Q40 122 42 92L46 70Q80 72 92 48Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M84 2Q122 -6 122 30Q118 64 90 60Q76 34 84 2Z" fill="#C9A7B0" stroke="#111111" stroke-width="3"/>
<path d="M44 72Q36 88 22 84Q30 78 32 68Z" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="50" cy="28" r="3.12" fill="#111111"/>
<circle cx="50.0" cy="28" r="3.12" fill="#111111"/>
</g>
<g transform="translate(93 92) scale(.275)">
<path d="M66 126V96H94V126ZM204 126V96H232V126Z" fill="#7C8794" stroke="#111111" stroke-width="3"/>
<path d="M58 60Q58 10 120 6H196Q250 10 250 66V106H60Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M100 104V126H130V104M170 104V126H200V104" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M249 42L268 66" stroke="#111111" stroke-width="3"/>
<path d="M84 0Q38 -16 24 24Q16 60 24 92Q26 106 12 102L8 114Q40 122 42 92L46 70Q80 72 92 48Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M84 2Q122 -6 122 30Q118 64 90 60Q76 34 84 2Z" fill="#C9A7B0" stroke="#111111" stroke-width="3"/>
<path d="M44 72Q36 88 22 84Q30 78 32 68Z" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="50" cy="28" r="3.12" fill="#111111"/>
<circle cx="50.0" cy="28" r="3.12" fill="#111111"/>
</g>
<g transform="translate(175 92) scale(.275)">
<path d="M66 126V96H94V126ZM204 126V96H232V126Z" fill="#7C8794" stroke="#111111" stroke-width="3"/>
<path d="M58 60Q58 10 120 6H196Q250 10 250 66V106H60Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M100 104V126H130V104M170 104V126H200V104" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M249 42L268 66" stroke="#111111" stroke-width="3"/>
<path d="M84 0Q38 -16 24 24Q16 60 24 92Q26 106 12 102L8 114Q40 122 42 92L46 70Q80 72 92 48Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M84 2Q122 -6 122 30Q118 64 90 60Q76 34 84 2Z" fill="#C9A7B0" stroke="#111111" stroke-width="3"/>
<path d="M44 72Q36 88 22 84Q30 78 32 68Z" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="50" cy="28" r="3.12" fill="#111111"/>
<circle cx="50.0" cy="28" r="3.12" fill="#111111"/>
</g>
<g transform="translate(257 92) scale(.275)">
<path d="M66 126V96H94V126ZM204 126V96H232V126Z" fill="#7C8794" stroke="#111111" stroke-width="3"/>
<path d="M58 60Q58 10 120 6H196Q250 10 250 66V106H60Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M100 104V126H130V104M170 104V126H200V104" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M249 42L268 66" stroke="#111111" stroke-width="3"/>
<path d="M84 0Q38 -16 24 24Q16 60 24 92Q26 106 12 102L8 114Q40 122 42 92L46 70Q80 72 92 48Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M84 2Q122 -6 122 30Q118 64 90 60Q76 34 84 2Z" fill="#C9A7B0" stroke="#111111" stroke-width="3"/>
<path d="M44 72Q36 88 22 84Q30 78 32 68Z" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="50" cy="28" r="3.12" fill="#111111"/>
<circle cx="50.0" cy="28" r="3.12" fill="#111111"/>
</g>
<g transform="translate(52 38) scale(.275)">
<path d="M66 126V96H94V126ZM204 126V96H232V126Z" fill="#7C8794" stroke="#111111" stroke-width="3"/>
<path d="M58 60Q58 10 120 6H196Q250 10 250 66V106H60Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M100 104V126H130V104M170 104V126H200V104" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M249 42L268 66" stroke="#111111" stroke-width="3"/>
<path d="M84 0Q38 -16 24 24Q16 60 24 92Q26 106 12 102L8 114Q40 122 42 92L46 70Q80 72 92 48Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M84 2Q122 -6 122 30Q118 64 90 60Q76 34 84 2Z" fill="#C9A7B0" stroke="#111111" stroke-width="3"/>
<path d="M44 72Q36 88 22 84Q30 78 32 68Z" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="50" cy="28" r="3.12" fill="#111111"/>
<circle cx="50.0" cy="28" r="3.12" fill="#111111"/>
</g>
<g transform="translate(134 38) scale(.275)">
<path d="M66 126V96H94V126ZM204 126V96H232V126Z" fill="#7C8794" stroke="#111111" stroke-width="3"/>
<path d="M58 60Q58 10 120 6H196Q250 10 250 66V106H60Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M100 104V126H130V104M170 104V126H200V104" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M249 42L268 66" stroke="#111111" stroke-width="3"/>
<path d="M84 0Q38 -16 24 24Q16 60 24 92Q26 106 12 102L8 114Q40 122 42 92L46 70Q80 72 92 48Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M84 2Q122 -6 122 30Q118 64 90 60Q76 34 84 2Z" fill="#C9A7B0" stroke="#111111" stroke-width="3"/>
<path d="M44 72Q36 88 22 84Q30 78 32 68Z" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="50" cy="28" r="3.12" fill="#111111"/>
<circle cx="50.0" cy="28" r="3.12" fill="#111111"/>
</g>
<g transform="translate(216 38) scale(.275)">
<path d="M66 126V96H94V126ZM204 126V96H232V126Z" fill="#7C8794" stroke="#111111" stroke-width="3"/>
<path d="M58 60Q58 10 120 6H196Q250 10 250 66V106H60Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M100 104V126H130V104M170 104V126H200V104" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M249 42L268 66" stroke="#111111" stroke-width="3"/>
<path d="M84 0Q38 -16 24 24Q16 60 24 92Q26 106 12 102L8 114Q40 122 42 92L46 70Q80 72 92 48Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M84 2Q122 -6 122 30Q118 64 90 60Q76 34 84 2Z" fill="#C9A7B0" stroke="#111111" stroke-width="3"/>
<path d="M44 72Q36 88 22 84Q30 78 32 68Z" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="50" cy="28" r="3.12" fill="#111111"/>
<circle cx="50.0" cy="28" r="3.12" fill="#111111"/>
</g>
<g transform="translate(93 -16) scale(.275)">
<path d="M66 126V96H94V126ZM204 126V96H232V126Z" fill="#7C8794" stroke="#111111" stroke-width="3"/>
<path d="M58 60Q58 10 120 6H196Q250 10 250 66V106H60Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M100 104V126H130V104M170 104V126H200V104" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M249 42L268 66" stroke="#111111" stroke-width="3"/>
<path d="M84 0Q38 -16 24 24Q16 60 24 92Q26 106 12 102L8 114Q40 122 42 92L46 70Q80 72 92 48Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M84 2Q122 -6 122 30Q118 64 90 60Q76 34 84 2Z" fill="#C9A7B0" stroke="#111111" stroke-width="3"/>
<path d="M44 72Q36 88 22 84Q30 78 32 68Z" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="50" cy="28" r="3.12" fill="#111111"/>
<circle cx="50.0" cy="28" r="3.12" fill="#111111"/>
</g>
<g transform="translate(175 -16) scale(.275)">
<path d="M66 126V96H94V126ZM204 126V96H232V126Z" fill="#7C8794" stroke="#111111" stroke-width="3"/>
<path d="M58 60Q58 10 120 6H196Q250 10 250 66V106H60Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M100 104V126H130V104M170 104V126H200V104" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M249 42L268 66" stroke="#111111" stroke-width="3"/>
<path d="M84 0Q38 -16 24 24Q16 60 24 92Q26 106 12 102L8 114Q40 122 42 92L46 70Q80 72 92 48Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M84 2Q122 -6 122 30Q118 64 90 60Q76 34 84 2Z" fill="#C9A7B0" stroke="#111111" stroke-width="3"/>
<path d="M44 72Q36 88 22 84Q30 78 32 68Z" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="50" cy="28" r="3.12" fill="#111111"/>
<circle cx="50.0" cy="28" r="3.12" fill="#111111"/>
</g>
<g transform="translate(134 -70) scale(.275)">
<path d="M66 126V96H94V126ZM204 126V96H232V126Z" fill="#7C8794" stroke="#111111" stroke-width="3"/>
<path d="M58 60Q58 10 120 6H196Q250 10 250 66V106H60Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M100 104V126H130V104M170 104V126H200V104" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M249 42L268 66" stroke="#111111" stroke-width="3"/>
<path d="M84 0Q38 -16 24 24Q16 60 24 92Q26 106 12 102L8 114Q40 122 42 92L46 70Q80 72 92 48Z" fill="#8F9BA8" stroke="#111111" stroke-width="3"/>
<path d="M84 2Q122 -6 122 30Q118 64 90 60Q76 34 84 2Z" fill="#C9A7B0" stroke="#111111" stroke-width="3"/>
<path d="M44 72Q36 88 22 84Q30 78 32 68Z" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="50" cy="28" r="3.12" fill="#111111"/>
<circle cx="50.0" cy="28" r="3.12" fill="#111111"/>
</g>
''',
  'tree': '''
<path d="M144 122L152 -10H190L198 122Q212 128 218 132H124Q134 128 144 122Z" fill="#A8512A" stroke="#111111" stroke-width="3"/>
<path d="M160 116L163 60M172 118V74M184 116L181 50" stroke="#111111" stroke-width="3"/>
<path d="M108 50Q78 44 88 18Q70 -6 98 -20Q96 -50 128 -52Q136 -84 172 -84Q208 -84 214 -52Q246 -50 244 -20Q272 -6 254 18Q264 44 234 50Q214 62 198 42Q172 60 146 42Q128 62 108 50Z" fill="#1E7A3C" stroke="#111111" stroke-width="3"/>
<circle cx="160" cy="-22" r="4.16" fill="#111111"/>
<circle cx="188.8" cy="-22" r="4.16" fill="#111111"/>
<path d="M162 0Q172 -10 184 0" stroke="#111111" stroke-width="3"/>
''',
  'pool': '''
<path d="M34 34H308L338 92H4Z" fill="#9ED3F0" stroke="#111111" stroke-width="3"/>
<rect x="4" y="92" width="334" height="36" rx="4" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M92 36L70 90M144 36L136 90M198 36L206 90M250 36L272 90" stroke="#3C5FB0" stroke-width="3" stroke-dasharray="7 7"/>
<path d="M22 104H320" stroke="#3C5FB0" stroke-width="6" stroke-dasharray="12 12"/>
<circle cx="171" cy="58" r="10" fill="#FFC83D" stroke="#111111" stroke-width="3"/>
<path d="M162 55A10 10 0 0 1 180 55Z" fill="#C8281E" stroke="#111111" stroke-width="3"/>
<path d="M150 66Q160 74 171 70Q184 74 194 66" stroke="#111111" stroke-width="3"/>
''',
  'chickens': '''
<rect x="4" y="122" width="334" height="7" rx="2" fill="#BDBDBD" stroke="#111111" stroke-width="3"/>
<g transform="translate(45 102) scale(0.72)">
<path d="M-34 14Q-40 -22 0 -24Q40 -22 36 14Q20 26 0 26Q-22 26 -34 14Z" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M20 8Q34 -8 46 -2L56 -10" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M-20 8Q-34 -8 -44 0L-54 -8" fill="#C98326" stroke="#111111" stroke-width="3"/>
<circle cx="58" cy="-13" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="-57" cy="-10" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M-14 -8Q0 -16 14 -8M-6 6Q0 10 6 6" stroke="#111111" stroke-width="3"/>
</g>
<g transform="translate(129 102) scale(0.72)">
<path d="M-34 14Q-40 -22 0 -24Q40 -22 36 14Q20 26 0 26Q-22 26 -34 14Z" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M20 8Q34 -8 46 -2L56 -10" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M-20 8Q-34 -8 -44 0L-54 -8" fill="#C98326" stroke="#111111" stroke-width="3"/>
<circle cx="58" cy="-13" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="-57" cy="-10" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M-14 -8Q0 -16 14 -8M-6 6Q0 10 6 6" stroke="#111111" stroke-width="3"/>
</g>
<g transform="translate(213 102) scale(0.72)">
<path d="M-34 14Q-40 -22 0 -24Q40 -22 36 14Q20 26 0 26Q-22 26 -34 14Z" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M20 8Q34 -8 46 -2L56 -10" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M-20 8Q-34 -8 -44 0L-54 -8" fill="#C98326" stroke="#111111" stroke-width="3"/>
<circle cx="58" cy="-13" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="-57" cy="-10" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M-14 -8Q0 -16 14 -8M-6 6Q0 10 6 6" stroke="#111111" stroke-width="3"/>
</g>
<g transform="translate(297 102) scale(0.72)">
<path d="M-34 14Q-40 -22 0 -24Q40 -22 36 14Q20 26 0 26Q-22 26 -34 14Z" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M20 8Q34 -8 46 -2L56 -10" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M-20 8Q-34 -8 -44 0L-54 -8" fill="#C98326" stroke="#111111" stroke-width="3"/>
<circle cx="58" cy="-13" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="-57" cy="-10" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M-14 -8Q0 -16 14 -8M-6 6Q0 10 6 6" stroke="#111111" stroke-width="3"/>
</g>
<g transform="translate(87 54) scale(0.72)">
<path d="M-34 14Q-40 -22 0 -24Q40 -22 36 14Q20 26 0 26Q-22 26 -34 14Z" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M20 8Q34 -8 46 -2L56 -10" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M-20 8Q-34 -8 -44 0L-54 -8" fill="#C98326" stroke="#111111" stroke-width="3"/>
<circle cx="58" cy="-13" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="-57" cy="-10" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M-14 -8Q0 -16 14 -8M-6 6Q0 10 6 6" stroke="#111111" stroke-width="3"/>
</g>
<g transform="translate(171 54) scale(0.72)">
<path d="M-34 14Q-40 -22 0 -24Q40 -22 36 14Q20 26 0 26Q-22 26 -34 14Z" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M20 8Q34 -8 46 -2L56 -10" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M-20 8Q-34 -8 -44 0L-54 -8" fill="#C98326" stroke="#111111" stroke-width="3"/>
<circle cx="58" cy="-13" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="-57" cy="-10" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M-14 -8Q0 -16 14 -8M-6 6Q0 10 6 6" stroke="#111111" stroke-width="3"/>
</g>
<g transform="translate(255 54) scale(0.72)">
<path d="M-34 14Q-40 -22 0 -24Q40 -22 36 14Q20 26 0 26Q-22 26 -34 14Z" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M20 8Q34 -8 46 -2L56 -10" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M-20 8Q-34 -8 -44 0L-54 -8" fill="#C98326" stroke="#111111" stroke-width="3"/>
<circle cx="58" cy="-13" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="-57" cy="-10" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M-14 -8Q0 -16 14 -8M-6 6Q0 10 6 6" stroke="#111111" stroke-width="3"/>
</g>
<g transform="translate(129 6) scale(0.72)">
<path d="M-34 14Q-40 -22 0 -24Q40 -22 36 14Q20 26 0 26Q-22 26 -34 14Z" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M20 8Q34 -8 46 -2L56 -10" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M-20 8Q-34 -8 -44 0L-54 -8" fill="#C98326" stroke="#111111" stroke-width="3"/>
<circle cx="58" cy="-13" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="-57" cy="-10" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M-14 -8Q0 -16 14 -8M-6 6Q0 10 6 6" stroke="#111111" stroke-width="3"/>
</g>
<g transform="translate(213 6) scale(0.72)">
<path d="M-34 14Q-40 -22 0 -24Q40 -22 36 14Q20 26 0 26Q-22 26 -34 14Z" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M20 8Q34 -8 46 -2L56 -10" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M-20 8Q-34 -8 -44 0L-54 -8" fill="#C98326" stroke="#111111" stroke-width="3"/>
<circle cx="58" cy="-13" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="-57" cy="-10" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M-14 -8Q0 -16 14 -8M-6 6Q0 10 6 6" stroke="#111111" stroke-width="3"/>
</g>
<g transform="translate(171 -42) scale(0.72)">
<path d="M-34 14Q-40 -22 0 -24Q40 -22 36 14Q20 26 0 26Q-22 26 -34 14Z" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M20 8Q34 -8 46 -2L56 -10" fill="#C98326" stroke="#111111" stroke-width="3"/>
<path d="M-20 8Q-34 -8 -44 0L-54 -8" fill="#C98326" stroke="#111111" stroke-width="3"/>
<circle cx="58" cy="-13" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<circle cx="-57" cy="-10" r="5" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M-14 -8Q0 -16 14 -8M-6 6Q0 10 6 6" stroke="#111111" stroke-width="3"/>
</g>
''',
  'jumboJet': '''
<path d="M292 92L322 28H342L330 98Z" fill="#FF4F00" stroke="#111111" stroke-width="3"/>
<path d="M14 108Q22 84 52 78Q64 62 92 62H128Q142 64 150 76H290Q326 80 336 98Q330 116 292 122H60Q20 122 14 108Z" fill="#ffffff" stroke="#111111" stroke-width="3"/>
<path d="M150 108H206L262 152H234Z" fill="#CAC9C0" stroke="#111111" stroke-width="3"/>
<path d="M286 96H318L338 110H314Z" fill="#CAC9C0" stroke="#111111" stroke-width="3"/>
<rect x="164" y="128" width="34" height="16" rx="7" fill="#FF4F00" stroke="#111111" stroke-width="3"/>
<path d="M40 84L56 82V91H34Z" fill="#111111"/>
<path d="M78 71H128" stroke="#111111" stroke-width="4" stroke-dasharray="1 9"/>
<path d="M76 94H284" stroke="#111111" stroke-width="4" stroke-dasharray="1 9"/>
<path d="M18 111H326" stroke="#FF4F00" stroke-width="4"/>
''',
};
