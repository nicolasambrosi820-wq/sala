do {
    func advice(_ issue:Advice118.Issue,_ f:Double,_ db:Double,_ headroom:Double=18)->Results118 {
        let margin=Drive118.Margin(spl:100,headroom:headroom)
        let e=Advice118.Evidence(issue:issue,hz:f,phone:true,schroederHz:170,repeated:true,margin:margin,requestDB:db)
        return Advice118.report(e,check:c)
    }
    let sbir=advice(.sbir,85,10)
    expect118(sbir.actions.count==2 && sbir.details.requestedPowerFactor==10,"D no SBIR boost")
    expect118(advice(.null,70,2).actions.count==2,"D null")
    expect118(advice(.peak,210,-3).actions.count==2,"D Schroeder")
    expect118(advice(.peak,40,-3).actions.count==1,"D masked")
    expect118(advice(.broadDeficit,90,2,4).actions.count==2,"D headroom")
    expect118(advice(.broadDeficit,90,2,10).actions.count==3,"D sufficient margin")
    let ordered=advice(.peak,90,-3)
    expect118(ordered.actions[0].hasPrefix("Sposta") && ordered.actions[1].contains("30–60") && ordered.actions[2].hasPrefix("EQ"),"D priority")
    expect118(!ordered.details.initiallyExpanded && ordered.details.curves != nil && ordered.details.meanAbsoluteDB != nil,"D disclosure")
    expect118(advice(.earlyReflection,1500,0).actions[1].contains("8–12"),"D panel")
}
