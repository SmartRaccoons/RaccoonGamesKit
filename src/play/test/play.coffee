{ assert } = require 'chai'
play = require '../play'


# a game of one question: each seat in turn says a number, three in all
Game =
  setup: ({game, options})->
    game.said = []
    game.most = options.most
  start: ({game})->
    game.users[0].ask = [['say', [1, 2, 3]]]
  command:
    say:
      fn: ({game, i, param})->
        game.said.push [i, param]
        game.delay = ['step.next', 1, {i}]
  step:
    next: ({game, i})->
      if game.said.length >= game.most
        game.delay = ['step.over', 0]
        return
      game.users[(i + 1) % game.users.length].ask = [['say', [1, 2, 3]], ['pass']]
    over: ({game})->
      game.end = true


describe 'play', ->
  call = null
  settle = null
  move = null

  beforeEach ->
    {call, settle, move} = play Game

  describe 'call: one of the game\'s functions, on a copy', ->
    it 'the game it left', ->
      before = {users: [{}, {}]}
      game = call before, 'setup', {options: {most: 3}}
      assert.deepEqual game, {users: [{}, {}], said: [], most: 3}
      # the game handed in is not the one that was changed
      assert.deepEqual before, {users: [{}, {}]}

    it 'chance is handed next to the game: a number, one of a list, and a list in a new order', ->
      Game.roll = ({game, random})->
        game.number = random.number()
        game.one = random.pick game.cards
        game.order = random.shuffle game.cards
      game = call {cards: [1, 2, 3, 4, 5]}, 'roll'
      assert.isAtLeast game.number, 0
      assert.isBelow game.number, 1
      assert.include [1, 2, 3, 4, 5], game.one
      assert.deepEqual [1, 2, 3, 4, 5], game.order.slice().sort()
      # the list handed in is as it was
      assert.deepEqual [1, 2, 3, 4, 5], game.cards
      delete Game.roll

    it 'chance of the test\'s own', ->
      Game.roll = ({game, random})->
        game.number = random.number()
        game.one = random.pick game.cards
        game.order = random.shuffle game.cards
      {call} = play Game, {random: {number: (-> 0.5), pick: ((list)-> list[0]), shuffle: (list)-> list.slice().reverse()}}
      game = call {cards: [1, 2, 3]}, 'roll'
      assert.deepEqual {cards: [1, 2, 3], number: 0.5, one: 1, order: [3, 2, 1]}, game
      delete Game.roll

    it 'by its path', ->
      game = call {users: [{}, {}], said: []}, 'command.say.fn', {i: 1, param: 2}
      assert.deepEqual game.said, [[1, 2]]
      assert.deepEqual game.delay, ['step.next', 1, {i: 1}]

    it 'nothing but data comes through', ->
      game = play({start: ({game})-> game.fn = (->); game.when = new Date 0}).call {}, 'start'
      assert.deepEqual game, {when: '1970-01-01T00:00:00.000Z'}

    it 'no such function', ->
      assert.throws (-> call {}, 'command.none.fn'), /Game.command.none.fn is not a function/
      assert.throws (-> call {}, 'step'), /Game.step is not a function/

  describe 'settle: the delays followed, by name', ->
    it 'one after another, till there is none', ->
      game = settle {users: [{}, {}], said: [[0, 1]], most: 1, delay: ['step.next', 1, {i: 0}]}
      assert.equal game.end, true
      assert.equal game.delay, undefined

    it 'no delay: the game as it is', ->
      assert.deepEqual settle({users: []}), {users: []}

    it 'a delay with no seconds: they are 0', ->
      for delay in [['step.over'], ['step.over', null]]
        game = settle {users: [{}, {}], delay}
        assert.equal game.delay, undefined

    it 'a delay that is a function, or whose seconds are not a number', ->
      assert.throws (-> settle {delay: [(->), 1]}), /name of a function/
      assert.throws (-> settle {delay: ['step.over', '1']}), /seconds/
      assert.throws (-> settle {delay: ['step.over', -1]}), /seconds/

    it 'a delay that never ends', ->
      loop_ = play {step: again: ({game})-> game.delay = ['step.again', 0]}
      assert.throws (-> loop_.settle {delay: ['step.again', 0]}), /never ends/

  describe 'move: the seat that is asked plays', ->
    game = null
    beforeEach ->
      game = settle call call({users: [{}, {}]}, 'setup', {options: {most: 2}}), 'start'

    it 'the first question, answered by choose, and the delays after it', ->
      seen = null
      game = move game, (question)->
        seen = question
        question.params[2]
      assert.deepEqual seen, {i: 0, command: 'say', params: [1, 2, 3], ask: [['say', [1, 2, 3]]]}
      assert.deepEqual game.said, [[0, 3]]
      assert.equal game.users[0].ask, null
      assert.deepEqual game.users[1].ask, [['say', [1, 2, 3]], ['pass']]

    it 'a whole game', ->
      game = move game, -> 1
      game = move game, ({ask})->
        assert.equal ask.length, 2
        2
      assert.deepEqual game.said, [[0, 1], [1, 2]]
      assert.equal game.end, true

    it 'nobody is asked', ->
      assert.throws (-> move {users: [{}, null]}, -> 1), /no seat is asked/

    describe 'a command that is no turn (waiting: false)', ->
      beforeEach ->
        Game.command.fold =
          waiting: false
          fn: ({game})-> game.end = true

      afterEach ->
        delete Game.command.fold

      it 'the seat that only holds one is not asked: the next seat plays its turn', ->
        game.users[0].ask = [['fold']]
        game.users[1].ask = [['fold'], ['say', [1, 2, 3]]]
        seen = null
        game = move game, (question)->
          seen = question
          2
        assert.deepEqual seen, {i: 1, command: 'say', params: [1, 2, 3], ask: [['fold'], ['say', [1, 2, 3]]]}
        assert.deepEqual game.said, [[1, 2]]

      it 'nobody holds a turn: no seat is asked', ->
        game.users[0].ask = [['fold']]
        assert.throws (-> move game, -> 1), /no seat is asked/

      it 'it is played like any function of the game', ->
        game.users[0].ask = [['fold']]
        assert.equal call(game, 'command.fold.fn', {i: 0}).end, true

    it 'a question in another shape', ->
      assert.throws (-> move {users: [{ask: ['say', [1]]}]}, -> 1), /list of \[command, params\]/
      assert.throws (-> move {users: [{ask: true}]}, -> 1), /list of \[command, params\]/
