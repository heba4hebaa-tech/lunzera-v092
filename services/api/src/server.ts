import { createApp } from './app';
import { config } from './config';

createApp().listen(config.port, () => console.log(`LUNZERA API listening on port ${config.port}`));
