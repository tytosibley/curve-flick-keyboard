/**
 * CurveFlick プリセット＆フリック文字テーブル（グリッド版）
 * v0.4.0
 */
(function (global) {
  'use strict';

  /**
   * 濁点・半濁点・小文字の循環変換マップ（iOS標準フリック準拠）
   */
  const MODIFIER_CYCLE = (() => {
    const groups = [
      ['あ', 'ぁ'], ['い', 'ぃ'], ['う', 'ぅ', 'ゔ'], ['え', 'ぇ'], ['お', 'ぉ'],
      ['か', 'が'], ['き', 'ぎ'], ['く', 'ぐ'], ['け', 'げ'], ['こ', 'ご'],
      ['さ', 'ざ'], ['し', 'じ'], ['す', 'ず'], ['せ', 'ぜ'], ['そ', 'ぞ'],
      ['た', 'だ'], ['ち', 'ぢ'], ['つ', 'っ', 'づ'], ['て', 'で'], ['と', 'ど'],
      ['は', 'ば', 'ぱ'], ['ひ', 'び', 'ぴ'], ['ふ', 'ぶ', 'ぷ'], ['へ', 'べ', 'ぺ'], ['ほ', 'ぼ', 'ぽ'],
      ['や', 'ゃ'], ['ゆ', 'ゅ'], ['よ', 'ょ'],
      ['わ', 'ゎ'],
      ['a', 'A'], ['b', 'B'], ['c', 'C'], ['d', 'D'], ['e', 'E'],
      ['f', 'F'], ['g', 'G'], ['h', 'H'], ['i', 'I'], ['j', 'J'],
      ['k', 'K'], ['l', 'L'], ['m', 'M'], ['n', 'N'], ['o', 'O'],
      ['p', 'P'], ['q', 'Q'], ['r', 'R'], ['s', 'S'], ['t', 'T'],
      ['u', 'U'], ['v', 'V'], ['w', 'W'], ['x', 'X'], ['y', 'Y'], ['z', 'Z'],
    ];
    const map = {};
    for (const g of groups) {
      for (let i = 0; i < g.length; i++) {
        map[g[i]] = g[(i + 1) % g.length];
      }
    }
    return map;
  })();

  /**
   * キー定義共通メタ
   * flick: [center, left, up, right, down]
   */
  const KEY_DEFS = {
    bs:    { id: 'bs',    role: 'backspace', label: '⌫',   kana: null,                         abc: null,                       num: null },
    space: { id: 'space', role: 'space',     label: '空白', kana: null,                         abc: null,                       num: null },
    enter: { id: 'enter', role: 'enter',     label: '⏎',   kana: null,                         abc: null,                       num: null },
    mod:   { id: 'mod',   role: 'modifier',  label: 'ﾞﾟ小', kana: null,                         abc: null,                       num: null },
    a:     { id: 'a',     role: 'char',      label: 'あ',   kana: ['あ', 'い', 'う', 'え', 'お'], abc: ['@', '#', '/', '_', '&'], num: ['1', '', '', '', ''] },
    ka:    { id: 'ka',    role: 'char',      label: 'か',   kana: ['か', 'き', 'く', 'け', 'こ'], abc: ['a', 'b', 'c', '', ''],   num: ['2', '', '', '', ''] },
    sa:    { id: 'sa',    role: 'char',      label: 'さ',   kana: ['さ', 'し', 'す', 'せ', 'そ'], abc: ['d', 'e', 'f', '', ''],   num: ['3', '', '', '', ''] },
    ta:    { id: 'ta',    role: 'char',      label: 'た',   kana: ['た', 'ち', 'つ', 'て', 'と'], abc: ['g', 'h', 'i', '', ''],   num: ['4', '', '', '', ''] },
    na:    { id: 'na',    role: 'char',      label: 'な',   kana: ['な', 'に', 'ぬ', 'ね', 'の'], abc: ['j', 'k', 'l', '', ''],   num: ['5', '', '', '', ''] },
    ha:    { id: 'ha',    role: 'char',      label: 'は',   kana: ['は', 'ひ', 'ふ', 'へ', 'ほ'], abc: ['m', 'n', 'o', '', ''],   num: ['6', '', '', '', ''] },
    ma:    { id: 'ma',    role: 'char',      label: 'ま',   kana: ['ま', 'み', 'む', 'め', 'も'], abc: ['p', 'q', 'r', 's', ''],  num: ['7', '', '', '', ''] },
    ya:    { id: 'ya',    role: 'char',      label: 'や',   kana: ['や', '（', 'ゆ', '）', 'よ'], abc: ['t', 'u', 'v', '', ''],   num: ['8', '', '', '', ''] },
    ra:    { id: 'ra',    role: 'char',      label: 'ら',   kana: ['ら', 'り', 'る', 'れ', 'ろ'], abc: ['w', 'x', 'y', 'z', ''],  num: ['9', '', '', '', ''] },
    wa:    { id: 'wa',    role: 'char',      label: 'わ',   kana: ['わ', 'を', 'ん', 'ー', '〜'], abc: ['\'', '"', ':', ';', ''], num: ['0', '(', ')', '-', '+'] },
    punc:  { id: 'punc',  role: 'char',      label: '、。', kana: ['、', '。', '？', '！', '…'], abc: ['.', ',', '?', '!', ''],  num: ['.', ',', '?', '!', '*'] },
    num:   { id: 'num',   role: 'mode-num',  label: '☆123', kana: null,                         abc: null,                       num: null },
    abc:   { id: 'abc',   role: 'mode-abc',  label: 'ABC',  kana: null,                         abc: null,                       num: null },
    kana:  { id: 'kana',  role: 'mode-kana', label: 'かな', kana: null,                         abc: null,                       num: null },
    hand:  { id: 'hand',  role: 'hand',      label: '🖐',   kana: null,                         abc: null,                       num: null },
  };

  /**
   * 5列 × 4行 のプリセット
   */
  const PRESETS = {
    'left-basic': {
      name: '左手・標準配置',
      colWidths: [0.95, 1.0, 1.0, 1.0, 1.15],
      rowHeights: [1.0, 1.0, 1.0, 1.0],
      height: 270,
      grid: [
        ['bs',    'a',  'ka',   'sa',    'num'],
        ['enter', 'ta', 'na',   'ha',    'abc'],
        ['enter', 'ma', 'ya',   'ra',    'kana'],
        ['mod',   'wa', 'punc', 'space', 'hand'],
      ],
    },
    'right-basic': {
      name: '右手・左右反転',
      colWidths: [1.15, 1.0, 1.0, 1.0, 0.95],
      rowHeights: [1.0, 1.0, 1.0, 1.0],
      height: 270,
      grid: [
        ['num',  'sa',    'ka',   'a',  'bs'],
        ['abc',  'ha',    'na',   'ta', 'enter'],
        ['kana', 'ra',    'ya',   'ma', 'enter'],
        ['hand', 'space', 'punc', 'wa', 'mod'],
      ],
    },
    'flat': {
      name: '均等',
      colWidths: [1.0, 1.0, 1.0, 1.0, 1.0],
      rowHeights: [1.0, 1.0, 1.0, 1.0],
      height: 260,
      grid: [
        ['bs',    'a',  'ka',   'sa',    'num'],
        ['enter', 'ta', 'na',   'ha',    'abc'],
        ['enter', 'ma', 'ya',   'ra',    'kana'],
        ['mod',   'wa', 'punc', 'space', 'hand'],
      ],
    },
  };

  function clone(obj) {
    return JSON.parse(JSON.stringify(obj));
  }

  global.CurveFlickPresets = {
    KEY_DEFS,
    MODIFIER_CYCLE,
    PRESETS,
    clone,
  };
})(window);
