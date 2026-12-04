# A game's rules played the way the platform plays them, for the game's own
# tests: every call gets the game as JSON and hands JSON back, so nothing
# but data lives between two calls, and a delay is followed by its name. A
# rule that keeps something outside the game, or leaves a function in it,
# fails here.
#
#   { call, settle, move } = require('raccoongames-kit/play') Game
#   game = call {users: [{}, {}, {}]}, 'setup', {options: {...}}
#   game = settle call game, 'start'
#   game = move game, ({command, params})-> params[0]
#
# Chance is handed to every call next to the game, as the platform hands
# it: random.number() is a number as Math.random gives it, random.pick(list)
# one of the list, and random.shuffle(list) the list in a new order. A test
# that wants its own deal passes its own:
#
#   play = require('raccoongames-kit/play') Game, {random: {shuffle: (list)-> list.slice()}}
assert = require 'assert'


copy = (value)-> JSON.parse JSON.stringify value

chance =
  number: -> Math.random()
  pick: (list)-> list[ Math.floor chance.number() * list.length ]
  shuffle: (list)->
    list = list.slice()
    for i in [0...list.length]
      j = Math.floor chance.number() * (i + 1)
      [list[i], list[j]] = [list[j], list[i]]
    list

module.exports = (Game, {random = chance} = {})->
  # one of the game's functions, by its path ('start', 'command.card.fn',
  # 'step.trick'), on a copy of the game; answers the game it left
  call = (game, path, params = {})->
    fn = path.split('.').reduce ((o, k)-> o?[k]), Game
    assert.equal typeof fn, 'function', "Game.#{path} is not a function"
    p = copy Object.assign {}, params, {game}
    p.random = random
    fn p
    copy p.game

  # what the last call left to be run later, game.delay = [path, seconds,
  # params]: run now, and again while there is more. Seconds left out are 0.
  settle = (game)->
    for _ in [0...1000]
      if !game.delay
        return game
      [path, seconds, params] = game.delay
      assert.equal typeof path, 'string', 'game.delay[0] has to be the name of a function'
      assert.ok typeof (seconds ? 0) is 'number' and 0 <= (seconds ? 0) < Infinity, 'game.delay[1] has to be seconds'
      delete game.delay
      game = call game, path, params
    assert.fail 'game.delay never ends'

  # a turn: a command a seat is asked to answer. One marked waiting: false
  # may stand in an ask too, as something the seat is allowed meanwhile, but
  # it is no turn: nobody waits for it.
  turn = ([command])-> Game.command?[command]?.waiting isnt false

  # The first seat that is asked for a turn makes its move. An ask is a
  # list of [command, params]; `choose` gets {i, command, params, ask} for
  # the first turn in it and answers what to play. Then the delays are
  # followed.
  move = (game, choose)->
    i = game.users.findIndex (u)->
      if !( u and u.ask )
        return false
      assert.ok Array.isArray(u.ask) and Array.isArray(u.ask[0]), 'ask has to be a list of [command, params]'
      u.ask.some turn
    assert.notEqual i, -1, 'no seat is asked'
    ask = game.users[i].ask
    [command, params] = ask.find turn
    assert.equal typeof command, 'string', 'a question starts with the name of a command'
    param = choose {i, command, params, ask}
    game.users[i].ask = null
    settle call game, "command.#{command}.fn", {i, params, param}

  {call, settle, move}
