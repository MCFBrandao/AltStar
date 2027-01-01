from PIL import Image
a=[Image.open('/tmp/%s.png'%n) for n in('alts','rulesets','levels','own','inspect')]
o=Image.new('RGB',(sum(i.width for i in a)+80,max(i.height for i in a)+40),(18,20,24));x=20
for i in a:
    o.paste(i,(x,20));x+=i.width+20
o.save('/tmp/preview.png')
