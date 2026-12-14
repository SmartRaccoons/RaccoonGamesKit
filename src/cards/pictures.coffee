# The cards' pictures, the parts a card is drawn from: the ranks A K Q J T
# 9 to 2 and the suits c d h s as white glyphs, to take a color where they
# are drawn; uc ud uh us, each suit's big picture; cardback, the back's
# pattern, white too; cardshadow, the faint shade at a face's bottom. Each
# is an SVG, the source, and a PNG made from it here, 512 on its longer
# side, so a card on any screen draws a smaller copy of it, smooth
# everywhere (Chrome's GPU draws an SVG's curves rough).
#
#   require 'raccoongames-kit/cards/A.png'
#
#   npm run cards        after an SVG here changes
fs = require 'fs'
path = require 'path'
sharp = require 'sharp'

SIDE = 512
images = __dirname

do ->
  for file in fs.readdirSync(images) when file.endsWith '.svg'
    svg = fs.readFileSync path.join images, file
    { width, height } = await sharp(svg).metadata()
    # drawn at the density that makes its longer side SIDE, not enlarged after
    density = 72 * SIDE / Math.max width, height
    out = path.join images, file.replace /\.svg$/, '.png'
    await sharp(svg, { density }).png().toFile out
    console.log out
