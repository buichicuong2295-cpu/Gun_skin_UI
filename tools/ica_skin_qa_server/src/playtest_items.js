// QA prices and durations, independent of the production shop/economy.
export const PLAYTEST_ITEMS = [
  {id:10006,name:'Khóa mục tiêu',price:20,time:15,cooldown:2,buff:32},
  {id:10005,name:'Tăng tốc',price:20,time:15,cooldown:2,buff:64},
  {id:10007,name:'Đóng băng',price:30,time:8,cooldown:3,buff:16},
  {id:10010,name:'Giải băng',price:10,time:1,cooldown:2,buff:8192},
];
export const playtestItem = id => PLAYTEST_ITEMS.find(item => item.id === id);
