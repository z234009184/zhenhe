package com.danbo.shortplay;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
final class RequestLedger {
 private final LinkedHashMap<String,Boolean> owners=new LinkedHashMap<>();
 private final LinkedHashSet<String> cancelled=new LinkedHashSet<>();
 synchronized boolean begin(String id) { if(cancelled.remove(id)||owners.containsKey(id)||owners.size()>=2)return false;owners.put(id,false);return true; }
 synchronized boolean activate(String id) { if(!owners.containsKey(id)||cancelled.contains(id))return false;owners.put(id,true);return true; }
 synchronized void cancel(String id) { cancelled.add(id);while(cancelled.size()>64)cancelled.remove(cancelled.iterator().next()); }
 synchronized void finish(String id) {owners.remove(id);cancelled.remove(id);}
 synchronized int pending(){return (int)owners.values().stream().filter(v->!v).count();}
 synchronized int active(){return (int)owners.values().stream().filter(v->v).count();}
}
