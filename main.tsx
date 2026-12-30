import React from 'react';
import ReactDOM from 'react-dom/client';
import { BrowserRouter, useLocation } from 'react-router-dom';
import App from './App';
import './styles.css';

function Metadata(){const location=useLocation();React.useEffect(()=>{const slug=location.pathname.split('/').filter(Boolean).pop();const title=slug?`${slug.replaceAll('-',' ').replace(/\b\w/g,c=>c.toUpperCase())} | Diamond Hub BD`:'Free Fire Top-Up in Bangladesh | Diamond Hub BD';document.title=title;let meta=document.querySelector('meta[name="description"]');if(!meta){meta=document.createElement('meta');meta.setAttribute('name','description');document.head.append(meta);}meta.setAttribute('content','Buy Free Fire diamonds and memberships in Bangladesh with bKash or Nagad. Payments are manually reviewed by Diamond Hub BD.');},[location.pathname]);return null;}

ReactDOM.createRoot(document.getElementById('root')!).render(<React.StrictMode><BrowserRouter><Metadata/><App/></BrowserRouter></React.StrictMode>);
