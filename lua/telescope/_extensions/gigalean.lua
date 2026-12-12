local exports={}
for _,mode in ipairs({'theorem','type','paper','missing'}) do
  exports[mode]=function() require('gigalean').search(mode) end
end
return require('telescope').register_extension({exports=exports})
