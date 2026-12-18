// Shared by the iPhone app (JavaScriptCore) and the Windows preview.
// Portions and assumptions are listed in SOURCES.md. Only the bundled code is evaluated.
var Meals = (function () {
  "use strict";
  // Display name, kcal, serving unit, common transcriptions.
  const foods = [
    ["Apple",95,"medium","apple|apples|seb|सेब"],
    ["Bread",85,"slice","bread|breads|bread slice|bread slices|toast|toasts|ब्रेड"],
    ["Roti",80,"piece","roti|rotis|chapati|chapatis|chapatti|chapattis|phulka|phulkas|rotiyan|रोटी|रोटियां|चपाती"],
    ["Rice",170,"cup","rice|cooked rice|plain rice|steamed rice|chawal|चावल"],
    ["Dal",100,"half cup","dal|dhal|daal|plain dal|दाल"],
    ["Sabzi",150,"cup","sabzi|sabji|dry sabzi|sabzee|सब्जी|सब्ज़ी"],
    ["Chai",75,"cup","chai|tea|milk tea|masala chai|चाय"],
    ["Coffee",110,"cup","coffee|milk coffee|कॉफी"],
    ["Idli",75,"piece","idli|idly|idlis|idli s|इडली"],
    ["Dosa",125,"piece","dosa|dosas|plain dosa|plain dosas|डोसा"],
    ["Masala dosa",200,"piece","masala dosa|masala dosas|मसाला डोसा"],
    ["Sambar",110,"cup","sambar|sambhar|सांभर"],
    ["Poha",270,"cup","poha|pohe|पोहा|पोहे"],
    ["Upma",270,"cup","upma|upama|उपमा"],
    ["Paratha",150,"piece","paratha|parathas|parantha|paranthe|parathe|plain paratha|plain parathas|पराठा|पराठे"],
    ["Puri",80,"piece","puri|puris|poori|pooris|पूरी"],
    ["Khichdi",200,"cup","khichdi|khichadi|khichri|kichidi|खिचड़ी"],
    ["Boiled egg",90,"piece","egg|eggs|boiled egg|boiled eggs|anda|ande|अंडा|अंडे"],
    ["Fried egg",160,"piece","fried egg|fried eggs"],
    ["Omelette",160,"piece","omelet|omelets|omelette|omelettes"],
    ["Chicken curry",240,"¾ cup","chicken curry"],
    ["Mutton curry",260,"¾ cup","mutton curry"],
    ["Lassi",110,"cup","lassi|sweet lassi|लस्सी"],
    ["Samosa",200,"piece","samosa|samosas|samose|समोसा|समोसे"],
    ["Vada",70,"piece","vada|vadas|medu vada|medu vadas"],
    ["Dahi vada",90,"piece","dahi vada|dahi vadas"],
    ["Banana",110,"medium","banana|bananas|kela|kele|केला|केले"],
    ["Orange",80,"medium","orange|oranges|santra|संतरा"]
  ];
  const names = new Map();
  for (const food of foods) for (const alias of food[3].split("|")) names.set(alias, food);
  const numbers = new Map();
  ["one a an ek एक","two do दो","three teen तीन","four char chaar चार","five paanch पांच पाँच","six chhe छह","seven saat सात","eight aath आठ","nine nau नौ","ten das दस","eleven","twelve"].forEach((s,i)=>{
    for (const k of s.split(" ")) numbers.set(k,i+1);
  });
  for (const k of ["half","aadha","aadhi","आधा","आधी"]) numbers.set(k,0.5);
  const unitTokens = new Map();
  for(const u of ["slice","piece","cup","bowl","katori","glass","medium","कटोरी","कप","स्लाइस"]) {
    unitTokens.set(u,u); unitTokens.set(u+"s",u);
  }
  unitTokens.set("glasses","glass");
  unitTokens.set("कटोरी","katori"); unitTokens.set("कप","cup"); unitTokens.set("स्लाइस","slice");
  const separators = new Set(["and","with","plus","aur","और","&",",","+"]);
  function group(hour){
    if(hour>=5 && hour<12) return "Breakfast";
    if(hour>=12 && hour<16) return "Lunch";
    if(hour>=19 && hour<23) return "Dinner";
    return "Snack";
  }
  function parse(input,hour){
    if (!Number.isInteger(hour) || hour<0 || hour>23) throw Error("Invalid local hour");
    const fail = error => ({error});
    const text = input.toLowerCase().trim().replace(/[०-९]/g,d=>String(d.charCodeAt(0)-2406))
      .replace(/[.!?।]+$/,"").replace(/['’]/g,"").replace(/[,;&+]/g,c=>" "+(c===";"?",":c)+" ")
      .replace(/\s+/g," ").trim()
      .replace(/^(?:(?:hey siri|please|add|log|record|i just ate|i just had|i ate|i had|ive had|maine|मैंने|mene) )+/,"")
      .replace(/ (?:please|khaya|khayi|khaye|खाया|खाई|खाए)$/,"")
      .replace(/\bhalf (?:a|an) /g,"half ");
    if(!text || text.length>350) return fail("Say a short meal, like two rotis and dal.");
    const tokens = text.split(" ");
    let i=0, kcal=0;
    const items=[];
    while(i<tokens.length) {
      if(items.length && separators.has(tokens[i])) {
        if(tokens[i++]==="," && tokens[i]==="and") i++;
        if(i===tokens.length) return fail("A food is missing. Repeat the whole meal.");
      }
      let n=1;
      if(numbers.has(tokens[i])) n=numbers.get(tokens[i++]);
      else if(/^\d+(\.\d+)?$/.test(tokens[i])) n=Number(tokens[i++]);
      if(n<=0 || n>20) return fail("Use a quantity above zero and up to 20.");
      let unit=unitTokens.get(tokens[i]);
      if(unit){ i++; if(tokens[i]==="of") i++; }
      let food;
      for(let size=Math.min(3,tokens.length-i);size>0;size--){
        food=names.get(tokens.slice(i,i+size).join(" "));
        if(food){ i+=size; break; }
      }
      if(!food) {
        if(["breaks","break"].includes(tokens[i])) return fail("Did you mean bread? Repeat the whole meal using slices of bread.");
        return fail("I missed part of that meal. Use listed foods and portions, like two rotis and dal.");
      }
      const [name,energy,base]=food;
      let factor=1;
      if(unit && unit!==base && !(unit==="piece" && ["medium","slice"].includes(base))){
        const cups={"half cup":0.5,"¾ cup":0.75,cup:1}[base];
        if(!cups || !["cup","bowl","katori","glass"].includes(unit))
          return fail("Try "+name+" in "+base+" portions.");
        factor=(unit==="katori"?0.5:1)/cups;
      }
      const calories=Math.round(n*energy*factor);
      if(!calories) return fail("Use a larger portion.");
      items.push({name,quantity:n,unit:unit||base,kcal:calories});
      kcal+=calories;
    }
    return {items,kcal,meal:group(hour)};
  }
  function describe(item){
    let u=item.unit;
    if(u==="piece") u="";
    else if(item.quantity!==1 && !["medium","half cup","¾ cup"].includes(u)) u+=u==="glass"?"es":"s";
    if(u==="half cup" || u==="¾ cup"){
      const cups=item.quantity*(u==="half cup"?0.5:0.75);
      return cups+(cups===1?" cup of ":" cups of ")+item.name.toLowerCase();
    }
    if(u && u!=="medium") u+=" of";
    return [item.quantity,u,item.name.toLowerCase()+(item.quantity>1 && ["medium","piece"].includes(item.unit)?"s":"")].filter(Boolean).join(" ");
  }
  function evaluate(input,hour) {
    const result=parse(input,hour);
    if(!result.error) result.label=result.items.map(describe).join(", ");
    return JSON.stringify(result);
  }
  return {evaluate,group,catalog:()=>JSON.stringify(foods.map(([name,kcal,unit])=>({name,kcal,unit})))};
})();
if(typeof module!=="undefined") module.exports=Meals;
