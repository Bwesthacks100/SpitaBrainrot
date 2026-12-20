--!strict
-- Static, allowlisted visual properties captured from the owner-supplied Creator Store models.
-- Provenance and unverified rights/access: docs/ZONE-ASSET-AUDIT.md.
-- This contains no source scripts, constraints, remotes, lights, sound, or physics.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local data = HttpService:JSONDecode([==[{"1211457946":[{"color":[0.929411768913269,0.9176470637321472,0.9176470637321472],"class":"Part","cf":[100.45697784423828,2.7987558841705322,-1346.8258056640625,-0.7071073651313782,0.7071073651313782,0,-0.7071073651313782,-0.7071073651313782,0,0,0,1],"shape":1,"name":"Light","children":[],"trans":0,"material":288,"reflect":0,"size":[2.440000057220459,0.5899999737739563,3.0899994373321533]}],"3049278531":[{"color":[1,0.6901960968971252,0],"class":"Part","cf":[-214.2001495361328,0.5,157.76060485839844,1.0000005960464478,6.039613253960852e-14,-5.960464477539063e-08,4.973799150320701e-14,1,4.4941828036826337e-13,5.960464477539063e-08,4.3876013933186186e-13,1.0000005960464478],"shape":1,"name":"_Water2","children":[{"trans":0.4000000059604645,"color":[1,0,0],"class":"Texture","face":1,"texture":"rbxassetid://698120463"}],"trans":0,"material":288,"reflect":0.30000001192092896,"size":[385.4000549316406,1,154.47866821289062]}],"3108354047":[{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-126.30000305175781,6.960000991821289,207.61000061035156,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.899999618530273,14.760001182556152,6.90000057220459]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-114.56000518798828,8.360000610351562,207.4199981689453,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.899999618530273,17.560001373291016,6.600000381469727]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-95.76000213623047,8.330001831054688,207.72998046875,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.899999618530273,14.580001831054688,6.600000381469727]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-99.36731719970703,8.171008110046387,208.33187866210938,0.9978402853012085,-0.03263186290860176,0.05701090395450592,0.032578736543655396,0.9994674324989319,0.0018613633001223207,-0.05704129859805107,0,0.9983718395233154],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[3.939999580383301,16.21000099182129,6.600000381469727]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-102.9000015258789,7.380000591278076,207.61000061035156,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.899999618530273,14.760001182556152,6.90000057220459]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-122.76731872558594,7.751012802124023,208.33187866210938,0.9978402853012085,-0.03263186290860176,0.05701090395450592,0.032578736543655396,0.9994674324989319,0.0018613633001223207,-0.05704129859805107,0,0.9983718395233154],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[3.939999580383301,16.21000099182129,6.600000381469727]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-105.83501434326172,7.8550004959106445,209.16000366210938,0.9935520887374878,-0.11337662488222122,0,0.11337662488222122,0.9935520887374878,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.509999752044678,15.710000991821289,7.260000228881836]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-119.16000366210938,7.910003662109375,207.72998046875,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.899999618530273,14.580001831054688,6.600000381469727]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-129.23501586914062,7.435003280639648,209.16000366210938,0.9935520887374878,-0.11337662488222122,0,0.11337662488222122,0.9935520887374878,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.509999752044678,15.710000991821289,7.260000228881836]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-110.12001037597656,7.130001068115234,208.86000061035156,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.899999618530273,14.760001182556152,6.90000057220459]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-133.52000427246094,6.710000991821289,208.86000061035156,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.899999618530273,14.760001182556152,6.90000057220459]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-91.16000366210938,8.780000686645508,207.4199981689453,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.899999618530273,17.560001373291016,6.600000381469727]}],"11687389472":[{"color":[0.38823530077934265,0.37254902720451355,0.3843137323856354],"class":"Part","cf":[1.7000007629394531,6.0000128746032715,129.1999969482422,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":788,"reflect":0,"size":[19,12,2]}],"12656184355":[{"color":[0.24313725531101227,0.250980406999588,0.27843138575553894],"class":"Part","cf":[1024.552490234375,17.197311401367188,-1246.779052734375,0,1,0,1,0,0,0,0,-1],"shape":1,"name":"Wall","children":[],"trans":0,"material":820,"reflect":0,"size":[7.024996757507324,8.44999885559082,1.6249980926513672]}],"11687402067":[{"color":[0.7686274647712708,0.1568627506494522,0.10980392247438431],"class":"Part","cf":[-55.29999923706055,6.0000128746032715,79.19999694824219,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":804,"reflect":0,"size":[19,12,2]}],"11687409605":[{"color":[0.501960813999176,0.7333333492279053,0.8588235378265381],"class":"Part","cf":[28.700000762939453,6.0000128746032715,39.20000076293945,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":1536,"reflect":0,"size":[19,12,2]}],"101651862787665":[{"color":[0.10588235408067703,0.16470588743686676,0.2078431397676468],"class":"Part","cf":[22.5,5,-9,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":848,"reflect":0,"size":[1,10,10]}],"105836608538550":[{"color":[0.06666667014360428,0.06666667014360428,0.06666667014360428],"class":"Part","cf":[-76.5650405883789,26.35698127746582,-2375.689208984375,0,-1,0,0,0,-1,1,0,0],"shape":1,"name":"Part","children":[],"trans":0.6000000238418579,"material":256,"reflect":0,"size":[29.600494384765625,1,48.75149917602539]},{"color":[0.06666667014360428,0.06666667014360428,0.06666667014360428],"class":"Part","cf":[-75.17728424072266,26.35698127746582,-2375.689208984375,0,-1,0,0,0,-1,1,0,0],"shape":1,"name":"Part","children":[],"trans":0.20000000298023224,"material":256,"reflect":0,"size":[29.600494384765625,1,48.75149917602539]},{"color":[0.06666667014360428,0.06666667014360428,0.06666667014360428],"class":"Part","cf":[-75.78390502929688,26.35698127746582,-2375.689208984375,0,-1,0,0,0,-1,1,0,0],"shape":1,"name":"Part","children":[],"trans":0.4000000059604645,"material":256,"reflect":0,"size":[29.600494384765625,1,48.75149917602539]},{"color":[0.06666667014360428,0.06666667014360428,0.06666667014360428],"class":"Part","cf":[-76.97477722167969,26.35698127746582,-2375.689208984375,0,-1,0,0,0,-1,1,0,0],"shape":1,"name":"Part","children":[],"trans":0.699999988079071,"material":256,"reflect":0,"size":[29.600494384765625,1,48.75149917602539]},{"color":[0.06666667014360428,0.06666667014360428,0.06666667014360428],"class":"Part","cf":[-77.53205108642578,26.35698127746582,-2375.689208984375,0,-1,0,0,0,-1,1,0,0],"shape":1,"name":"Part","children":[],"trans":0.8999999761581421,"material":256,"reflect":0,"size":[29.600494384765625,1,48.75149917602539]},{"color":[0.06666667014360428,0.06666667014360428,0.06666667014360428],"class":"Part","cf":[-74.52458953857422,26.35698127746582,-2375.689208984375,0,-1,0,0,0,-1,1,0,0],"shape":1,"name":"Part","children":[],"trans":0,"material":256,"reflect":0,"size":[29.600494384765625,1,48.75149917602539]},{"color":[0.06666667014360428,0.06666667014360428,0.06666667014360428],"class":"Part","cf":[-77.34729766845703,26.35698127746582,-2375.689208984375,0,-1,0,0,0,-1,1,0,0],"shape":1,"name":"Part","children":[],"trans":0.8500000238418579,"material":256,"reflect":0,"size":[29.600494384765625,1,48.75149917602539]}],"8654579793":[{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-74.79011535644531,13.387561798095703,17.992141723632812,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Gold Wall","children":[{"trans":0,"color":[1,1,1],"class":"Decal","face":5,"texture":"rbxassetid://2897170"},{"trans":0,"color":[1,1,1],"class":"Decal","face":1,"texture":"rbxassetid://2897170"},{"trans":0,"color":[1,1,1],"class":"Decal","face":2,"texture":"rbxassetid://2897170"},{"trans":0,"color":[1,1,1],"class":"Decal","face":4,"texture":"rbxassetid://2897170"},{"trans":0,"color":[1,1,1],"class":"Decal","face":3,"texture":"rbxassetid://2897170"},{"trans":0,"color":[1,1,1],"class":"Decal","face":0,"texture":"rbxassetid://2897170"}],"trans":0,"material":1056,"reflect":0,"size":[40.371803283691406,26.775123596191406,0.0010000000474974513]}],"137388531247424":[{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"MeshPart","texture":"","cf":[0,0.5,0,1,0,0,0,1,0,0,0,1],"mesh":"rbxassetid://105397320202882","name":"CelestialCircle","children":[],"trans":0,"material":256,"reflect":0,"size":[50.066925048828125,50.07966613769531,0.35647302865982056],"meshSize":[2.0026769638061523,2.0031867027282715,0.014258921146392822]}],"15508125361":[{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"MeshPart","texture":"","cf":[-1588.9783935546875,21.34986114501953,2833.56884765625,-1,0,0,0,1,0,0,0,-1],"mesh":"https://assetdelivery.roblox.com/v1/asset/?id=8020307961","name":"Snow tree (Free)","children":[{"normal":"","color":"rbxassetid://8020312901","class":"SurfaceAppearance","metalness":"","roughness":""}],"trans":0,"material":256,"reflect":0,"size":[30.10731315612793,42.69972229003906,26.911800384521484],"meshSize":[33.933982849121094,51.20000076293945,30.18705177307129]}],"15353654638":[{"color":[0.9058823585510254,0.9058823585510254,0.9254902005195618],"class":"MeshPart","texture":"","cf":[2.2341837882995605,1.7473312616348267,-18.12821388244629,1,0,0,0,1,0,0,0,1],"mesh":"rbxassetid://15353635174","name":"Mesh","children":[],"trans":0,"material":1552,"reflect":0,"size":[15.975482940673828,3.4946630001068115,16.19225311279297],"meshSize":[9.39228630065918,2.0545780658721924,9.519729614257812]}],"16069327423":[{"color":[0.9725490212440491,0.9725490212440491,0.9725490212440491],"class":"MeshPart","texture":"","cf":[-11.899703025817871,0.12529277801513672,-26.48775863647461,1,0,0,0,1,0,0,0,1],"mesh":"rbxassetid://2668491300","name":"Snow","children":[],"trans":0,"material":1328,"reflect":0,"size":[5.661389350891113,0.25,7.815720558166504],"meshSize":[978.9409790039062,50,980.4375]},{"color":[0.9725490212440491,0.9725490212440491,0.9725490212440491],"class":"MeshPart","texture":"","cf":[-14.980876922607422,0.3899931311607361,-26.48775863647461,1,0,0,0,1,0,0,0,1],"mesh":"rbxassetid://2668491300","name":"Snow","children":[],"trans":0,"material":1328,"reflect":0,"size":[8.356437683105469,0.779778003692627,7.815720558166504],"meshSize":[978.9409790039062,50,980.4375]}],"5533397292":[{"color":[0.01568627543747425,0.686274528503418,0.9254902005195618],"class":"MeshPart","texture":"","cf":[-61.6588134765625,3.5931951999664307,79.13201141357422,-1,0,0,0,0,-1,0,-1,0],"mesh":"rbxassetid://5533245667","name":"ice wall","children":[],"trans":0,"material":1536,"reflect":0,"size":[13.220000267028809,2.1640000343322754,7.2789998054504395],"meshSize":[50,6.084333419799805,23.918813705444336]}],"16164235601":[{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"MeshPart","texture":"","cf":[-15.050003051757812,1.0208733081817627,2.099975109100342,1,0,0,0,1,0,0,0,1],"mesh":"rbxassetid://8886220386","name":"MeshPart","children":[{"normal":"rbxassetid://8885892507","color":"rbxassetid://8885870218","class":"SurfaceAppearance","metalness":"","roughness":"rbxassetid://8885891274"}],"trans":0,"material":256,"reflect":0,"size":[100,2,100],"meshSize":[50,2.0417466163635254,50]}],"132757970707421":[{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"MeshPart","texture":"rbxassetid://123342689584210","cf":[0.002062559127807617,-0.002369999885559082,0.0018600672483444214,1,0,0,0,1,0,0,0,1],"mesh":"rbxassetid://118623500033302","name":"body_geom","children":[],"trans":0,"material":256,"reflect":0,"size":[1.0221519470214844,2,0.7648530006408691],"meshSize":[1.0221519470214844,2,0.7648530006408691]}],"11399290832":[{"color":[1,1,0],"class":"Part","cf":[523.5032348632812,127.62916564941406,-144.5274658203125,0.0002397638454567641,-0.00025005024508573115,1,-0.17365264892578125,-0.9848069548606873,-0.0002046156005235389,0.9848069548606873,-0.17365258932113647,-0.00027954301913268864],"shape":0,"name":"Under","children":[{"offset":[0,0,0],"meshType":5,"scale":[120.76826477050781,120.76828002929688,120.76824951171875],"class":"SpecialMesh","mesh":"rbxassetid://9982590","texture":"http://www.roblox.com/asset/?id=1529460"}],"trans":0.8999999761581421,"material":288,"reflect":0,"size":[104.39205932617188,104.39205932617188,104.39205932617188]},{"color":[1,1,0],"class":"Part","cf":[523.5032348632812,127.62916564941406,-144.5274658203125,-0.342209130525589,0.9396238923072815,0.00029196133255027235,-0.9396278858184814,-0.342197984457016,1.1091607120761182e-05,0.00011090876068919897,-0.0002721966302487999,0.9999998211860657],"shape":0,"name":"Under","children":[{"offset":[0,0,0],"meshType":5,"scale":[289.84381103515625,289.8438415527344,289.8437805175781],"class":"SpecialMesh","mesh":"http://www.roblox.com/asset/?id=1185246","texture":"http://www.roblox.com/asset/?id=61457305"}],"trans":0,"material":288,"reflect":0,"size":[104.39205932617188,104.39205932617188,104.39205932617188]}],"10947935377":[{"color":[0.22745098173618317,0.20392157137393951,0.40392157435417175],"class":"MeshPart","children":[{"trans":0,"color":[0,0,0],"class":"Texture","face":5,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":2,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":0,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":3,"texture":"rbxassetid://10216168173"}],"texture":"","cf":[-7.392504692077637,0.5796856880187988,-341.7492980957031,0,0,1,-1,0,0,0,-1,0],"mesh":"rbxassetid://10216140820","name":"Head","meshSize":[6.513190269470215,8.575518608093262,7.903017997741699],"trans":1,"material":528,"reflect":0,"size":[0.507444441318512,0.7500499486923218,0.6157776713371277]},{"color":[0.22745098173618317,0.20392157137393951,0.40392157435417175],"class":"MeshPart","children":[{"trans":0,"color":[0,0,0],"class":"Texture","face":5,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":2,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":0,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":3,"texture":"rbxassetid://10216168173"}],"texture":"","cf":[-7.199488639831543,0.8127378225326538,-339.4605407714844,0,0,1,-1,0,0,0,-1,0],"mesh":"rbxassetid://10216141077","name":"LegLeft","meshSize":[6.004302978515625,19.395832061767578,7.020751953125],"trans":1,"material":528,"reflect":0,"size":[0.46799105405807495,1.702162265777588,0.5471157431602478]},{"color":[0.22745098173618317,0.20392157137393951,0.40392157435417175],"class":"MeshPart","children":[{"trans":0,"color":[0,0,0],"class":"Texture","face":5,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":2,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":0,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":3,"texture":"rbxassetid://10216168173"}],"texture":"","cf":[-7.199488639831543,0.4857763350009918,-339.4605407714844,0,0,1,-1,0,0,0,-1,0],"mesh":"rbxassetid://10216141077","name":"LegRight","meshSize":[6.004302978515625,19.395832061767578,7.020751953125],"trans":1,"material":528,"reflect":0,"size":[0.46799105405807495,1.702162265777588,0.5471157431602478]},{"color":[0.22745098173618317,0.20392157137393951,0.40392157435417175],"class":"MeshPart","children":[{"trans":0,"color":[0,0,0],"class":"Texture","face":5,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":2,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":0,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":3,"texture":"rbxassetid://10216168173"}],"texture":"","cf":[-7.287994384765625,0.20369750261306763,-340.79937744140625,0,0,1,-1,0,0,0,-1,0],"mesh":"rbxassetid://10216140955","name":"ArmRight","meshSize":[5.228017807006836,18.065065383911133,5.184174060821533],"trans":1,"material":528,"reflect":0,"size":[0.407394140958786,1.4076788425445557,0.40390658378601074]},{"color":[0.22745098173618317,0.20392157137393951,0.40392157435417175],"class":"MeshPart","children":[{"trans":0,"color":[0,0,0],"class":"Texture","face":2,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":0,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":3,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":5,"texture":"rbxassetid://10216168173"}],"texture":"","cf":[-7.287991046905518,1.0210943222045898,-340.79937744140625,0,0,1,-0.9999998807907104,0,0,0,-0.9999998807907104,0],"mesh":"rbxassetid://10216140955","name":"ArmLeft","meshSize":[5.228017807006836,18.065065383911133,5.184174060821533],"trans":100,"material":528,"reflect":0,"size":[0.407394140958786,1.4076788425445557,0.40390658378601074]},{"color":[0.22745098173618317,0.20392157137393951,0.40392157435417175],"class":"MeshPart","children":[{"trans":0,"color":[0,0,0],"class":"Texture","face":5,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":2,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":0,"texture":"rbxassetid://10216168173"},{"trans":0,"color":[0,0,0],"class":"Texture","face":3,"texture":"rbxassetid://10216168173"}],"texture":"","cf":[-7.28033447265625,0.6324179768562317,-340.857177734375,0,0,1,-1,0,0,0,-1,0],"mesh":"rbxassetid://10216140673","name":"Torso","meshSize":[10.052218437194824,14.03176498413086,7.143092632293701],"trans":1,"material":528,"reflect":0,"size":[0.7834000587463379,1.3385807275772095,0.5567066073417664]}]}]==])
local assetIds = {
 ["Lava Canyon"] = {"11687389472", "12656184355", "3108354047"},
 ["Crystal Caves"] = {"11687409605", "5533397292", "16069327423", "16164235601"},
 ["Frozen Wasteland"] = {"11687409605", "5533397292", "16069327423", "16164235601", "132757970707421", "15508125361", "15353654638"},
 ["Black Hole"] = {"101651862787665"},
 ["Outer Space"] = {"105836608538550", "11399290832"},
 ["Golden Kingdom"] = {"8654579793"},
 ["Celestial Realm"] = {"1211457946", "137388531247424"},
 ["Dimensional Rift"] = {"10947935377"},
}
local floors = {["Lava Canyon"]="11687402067", ["Golden Kingdom"]="3049278531"}
local materials = {}
for _, value in Enum.Material:GetEnumItems() do materials[value.Value] = value end
local shapes = {}
for _, value in Enum.PartType:GetEnumItems() do shapes[value.Value] = value end
local faces = {}
for _, value in Enum.NormalId:GetEnumItems() do faces[value.Value] = value end
local function createPart(parent, item, cf, size)
 local p = Instance.new(if item.class == "MeshPart" then "Part" else item.class)
 p.Name = item.name
 p.Size = Vector3.new(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
 p.CFrame = cf
 p.Color = Color3.new(item.color[1], item.color[2], item.color[3])
 p.Material = materials[item.material] or Enum.Material.Plastic
 p.Transparency = math.clamp(item.trans, 0, 1)
 p.Reflectance = item.reflect
 if p:IsA("Part") and item.shape and shapes[item.shape] then p.Shape = shapes[item.shape] end
 p.Anchored = true
 p.CanCollide = false
 p.CanTouch = false
 p.CanQuery = false
 for _, child in item.children do
  if (child.class == "Decal" or child.class == "Texture") and faces[child.face] then
   local d = Instance.new(child.class)
   d.Texture = child.texture
   d.Face = faces[child.face]
   d.Transparency = child.trans
   d.Color3 = Color3.new(child.color[1], child.color[2], child.color[3])
   d.Parent = p
  elseif child.class == "SpecialMesh" then
   local m = Instance.new("SpecialMesh")
   local kinds = Enum.MeshType:GetEnumItems()
   for _, kind in kinds do if kind.Value == child.meshType then m.MeshType = kind break end end
   m.MeshId, m.TextureId = child.mesh, child.texture
   local factor = size.X / item.size[1]
   m.Scale = Vector3.new(child.scale[1], child.scale[2], child.scale[3]) * factor
   m.Offset = Vector3.new(child.offset[1], child.offset[2], child.offset[3]) * factor
   m.Parent = p
  end
 end
 if item.class == "MeshPart" then
  local mesh = Instance.new("SpecialMesh")
  mesh.MeshType = Enum.MeshType.FileMesh
  mesh.MeshId = item.mesh
  local texture = item.texture
  if texture == "" then
   for _, child in item.children do
    if child.class == "SurfaceAppearance" and child.color ~= "" then texture = child.color end
   end
  end
  mesh.TextureId = texture
  mesh.Scale = Vector3.new(size.X / item.meshSize[1], size.Y / item.meshSize[2], size.Z / item.meshSize[3])
  mesh.Parent = p
 end
 p.Parent = parent
 -- Serialized native MeshParts retain PBR maps, which runtime scripts cannot write.
 if item.class == "MeshPart" then
  local assets = ReplicatedStorage:FindFirstChild("Assets")
  local templates = assets and assets:FindFirstChild("ZonePbrModels")
  local id = string.match(item.mesh, "(%d+)$")
  local template = templates and id and templates:FindFirstChild(id)
  if template and template:IsA("MeshPart") then
   local native = template:Clone()
   native.Name, native.Size, native.CFrame = p.Name, p.Size, p.CFrame
   native.Color, native.Material, native.Transparency = p.Color, p.Material, p.Transparency
   native.Anchored, native.CanCollide, native.CanTouch, native.CanQuery = true, false, false, false
   native.Parent = p.Parent
   p:Destroy()
   return native
  end
 end
 return p
end
local ZoneAssetParts = {}
function ZoneAssetParts.build(zoneFolder, theme, halfWidth, zMid, span)
 local group = Instance.new("Folder")
 group.Name = "ImportedStaticVisuals"
 group.Parent = zoneFolder
 local floorId = floors[theme]
 if floorId then
  local floor = createPart(group, data[floorId][1], CFrame.new(0, 1.055, zMid), Vector3.new(halfWidth * 2, 0.04, span))
  if floorId == "3049278531" then floor.Transparency = 0.55 end
  floor:SetAttribute("SourceModelId", floorId)
  floor.Name = "SuppliedFloor"
 end
 local ids = assetIds[theme]
 if not ids then return end
 for index, id in ids do
  local items = data[id]
  local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
  for _, item in items do
   local pos = Vector3.new(item.cf[1], item.cf[2], item.cf[3])
   local sz = Vector3.new(item.size[1], item.size[2], item.size[3])
   lo = lo:Min(pos - sz / 2)
   hi = hi:Max(pos + sz / 2)
  end
  local center = (lo + hi) / 2
  local ext = hi - lo
  local limit = if id == "15508125361" then 20 else 12
  local scale = math.min(1, limit / math.max(ext.X, ext.Y, ext.Z))
  local grounded = id == "16069327423" or id == "16164235601" or id == "15508125361" or id == "15353654638"
  for _, side in {-1, 1} do
   local model = Instance.new("Model")
   model.Name = "Asset_" .. id .. "_" .. tostring(side)
   model:SetAttribute("SourceModelId", id)
   model.Parent = group
   local target = Vector3.new(side * (halfWidth + 18), if grounded then 1 + ext.Y * scale / 2 else 23, zMid + (index - (#ids + 1) / 2) * math.min(15, span / (#ids + 1)))
   for _, item in items do
    local original = CFrame.new(table.unpack(item.cf))
    local offset = (original.Position - center) * scale
    local size = Vector3.new(item.size[1], item.size[2], item.size[3]) * scale
    createPart(model, item, CFrame.new(target + offset) * original.Rotation, size)
   end
  end
 end
end
return ZoneAssetParts
